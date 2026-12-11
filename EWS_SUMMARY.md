# Rangkuman Sistem EWS (Early Warning System) SUAR

Dokumen ini merangkum komponen dan alur kerja modul **Early Warning System (EWS)** aplikasi SUAR pada **Cloud Backend (NestJS + PostGIS)** dan **Mobile Frontend (Flutter + Riverpod)**.

---

## Ringkasan Komponen EWS

### 1. Sisi Cloud Backend (NestJS)
- [main.ts](./backend/src/main.ts): Mengatur urutan resolusi DNS ke IPv4 secara global (`ipv4first`) untuk menghindari kegagalan koneksi IPv6 (`ENETUNREACH`) pada platform hosting cloud.
- [alerts.service.ts](./backend/src/alerts/alerts.service.ts):
  - Polling terjadwal ke API BMKG setiap 30 detik (`@Interval(30000)`).
  - Deduplikasi data gempa menggunakan hash SHA-256 (`DateTime` + `Coordinates`).
  - Penyaringan awal (`MIN_MAGNITUDE_EWS = 5.0`, `MAX_DEPTH_EWS = 300.0`, serta cakupan wilayah Jawa-Bali).
  - Kueri `ST_DWithin` PostGIS untuk menyaring perangkat kandidat, lookup raster Slab2, pemanggilan OpenQuake Microservice untuk menghitung PGA/MMI, serta fallback ke radius dinamis.
  - Pengiriman push notification FCM terpisah untuk perangkat zona merah tsunami (`TSUNAMI_EVACUATION_ALERT`) dan guncangan `MMI >= 5.0` (`EARTHQUAKE_ALERT`).
- [alerts.controller.ts](./backend/src/alerts/alerts.controller.ts): Menyediakan endpoint `POST /alerts/trigger-poll`, `POST /alerts/simulate`, `POST /alerts/calculate-impact`, dan `GET /alerts/latest`.
- [users.service.ts](./backend/src/users/users.service.ts) dan [users.controller.ts](./backend/src/users/users.controller.ts): Mengelola registrasi perangkat dan pembaruan lokasi aktif (`Geometry(Point, 4326)`) beserta lookup $V_{s30}$.

### 2. Sisi Mobile Frontend (Flutter)
- [suar_backend_service.dart](./frontend/lib/core/services/suar_backend_service.dart): Klien HTTP ke cloud backend dengan filter efisiensi sinkronisasi lokasi.
- [bmkg_service.dart](./frontend/lib/features/ews_ai/data/bmkg_service.dart): Mengambil data gempa terbaru dari endpoint backend `/alerts/latest`, lalu beralih ke API BMKG (`autogempa.json`) dan data luring bawaan apabila backend tidak terjangkau.
- [ews_provider.dart](./frontend/lib/features/ews_ai/presentation/ews_provider.dart): Menggabungkan pembacaan GPS `Geolocator`, pengecekan zona merah InaRISK, filter signifikansi ancaman di perangkat, dan pemanggilan analisis triage (`GeminiTriageService`).
- [user_notifier.dart](./frontend/lib/features/user/presentation/user_notifier.dart): Mendaftarkan token perangkat ke backend saat profil dibuat maupun saat startup aplikasi.

---

## Alur Penyaringan Dua Lapis

SUAR menerapkan penyaringan di server dan di perangkat agar peringatan tetap relevan dan pengguna tidak menerima alarm berulang untuk gempa yang jauh atau lemah:

```text
1. DATA GEMPA BMKG
        |
        v
2. LAPIS 1: PENYARINGAN DI SERVER (NestJS + PostGIS + OpenQuake)
   - Ambang awal: Magnitudo >= 5.0, Kedalaman <= 300 km, menjangkau Jawa-Bali
   - Coarse filter: PostGIS ST_DWithin (radius min. 500 km atau tsunamiReachRadius)
   - Evaluasi OpenQuake: kirim FCM ke zona merah tsunami atau MMI >= 5.0
   - Fallback: radius dinamis 50 km s.d. 250 km (dikurangi untuk gempa menengah/dalam)
        |
        v
3. LAPIS 2: PENYARINGAN DI PERANGKAT (Client-Side)
   - Abaikan gempa berumur > 120 menit pada EwsNotifier (> 30/60 menit di background)
   - Potensi tsunami / Mag >= 7.0  -> Signifikan di semua jarak
   - Mag >= 6.0                    -> Signifikan jika jarak <= 1.000 km
   - Mag >= 5.0                    -> Signifikan jika jarak <= 500 km
        |
        v
4. TRIAGE AI (GEMINI / PROTOKOL LOKAL) & TAMPILAN ALERT
```

### Lapis 1: Penyaringan Spasial di Server

1. **Ambang Batas Awal:** Backend memproses gempa dengan `magnitude >= 5.0`, `depth <= 300.0`, dan koordinat berada di atau menjangkau kotak batas Jawa-Bali (`lat: -9.20` s.d. `-5.00`, `lon: 105.00` s.d. `116.00`).
2. **Kalkulasi Hazard OpenQuake:** Perangkat kandidat dalam radius pencarian dikirim ke OpenQuake Microservice. Perangkat di zona merah tsunami (`isRedZone = true`) dalam `tsunamiReachRadius` (`250` km hingga `1.200` km tergantung magnitudo) menerima `TSUNAMI_EVACUATION_ALERT`. Perangkat lain dengan hasil $\text{MMI} \ge 5.0$ menerima `EARTHQUAKE_ALERT`.
3. **Fallback Radius Dinamis:** Jika OpenQuake Microservice gagal atau tidak mengembalikan hasil, backend menghitung radius dasar berdasarkan magnitudo dan potensi tsunami (`250` km untuk tsunami/`M >= 6.5`, `150` km untuk `M >= 6.0`, `100` km untuk `M >= 5.5`, `50` km untuk `M >= 5.0`), lalu mengalikannya dengan faktor kedalaman (`0.5` jika `depth >= 70` km, `0.75` jika `depth >= 30` km).
4. **Kueri PostGIS `ST_DWithin`:**
```sql
SELECT * FROM user_devices device
WHERE device.fcmToken IS NOT NULL
  AND ST_DWithin(
    device.lastLocation::geography,
    ST_SetSRID(ST_Point(:lon, :lat), 4326)::geography,
    :radius
  );
```

### Lapis 2: Penyaringan di Perangkat

Pada fungsi `checkLatestThreat()` di [ews_provider.dart](./frontend/lib/features/ews_ai/presentation/ews_provider.dart), perangkat menghitung jarak Haversine antara lokasi pengguna dan episentrum gempa memakai `Geolocator.distanceBetween`. Jika gempa berusia tidak lebih dari 120 menit dan lolos aturan jarak terhadap magnitudo, `EwsNotifier` menjalankan `GeminiTriageService` untuk menghasilkan rekomendasi `EVAKUASI` atau `BERLINDUNG`.

---

## Optimasi Sinkronisasi Lokasi GPS

Agar perangkat tidak mengirim pembaruan lokasi ke server secara terus-menerus, [suar_backend_service.dart](./frontend/lib/core/services/suar_backend_service.dart) hanya memanggil `updateLocation` ketika jarak perpindahan mencapai `>= 1000` meter atau selisih waktu mencapai `>= 30` menit sejak pembaruan terakhir:

```dart
if (distanceMeters >= 1000 || minutesElapsed >= 30) {
  shouldUpdate = true;
}
```
