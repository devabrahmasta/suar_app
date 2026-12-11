# Product Requirements Document: SUAR (Sistem Ubiquitous Adaptif Respons)

**Versi:** 1.0.0  
**Status:** Final (Selaras Implementasi)  
**Platform:** Android (Flutter), Cloud Backend (NestJS + PostGIS), Microservice (FastAPI + OpenQuake)  
**Konteks:** IDCamp Dicoding Challenge 2026 (Tema: *Small Apps for Big Preparedness*)  
**Tim:** Waladi Lintang Novianto, Pande Made Deva Brahmasta, Grace Rianty Butar Butar

---

## 1. Ringkasan Eksekutif

### 1.1 Latar Belakang Masalah

Indonesia berada di kawasan tektonik aktif dengan risiko gempa bumi dan tsunami yang tinggi. Ketika gempa besar terjadi, dua kendala utama yang dihadapi masyarakat adalah:

1. **Keterlambatan informasi yang relevan dengan lokasi:** Siaran peringatan gempa umum tidak selalu menjelaskan apakah guncangan di titik pengguna cukup berbahaya atau apakah pengguna berada di zona bahaya tsunami.
2. **Ketergantungan pada koneksi internet:** Aplikasi peta dan layanan komunikasi daring sering terganggu saat jaringan seluler padat atau terputus pascabencana, sehingga warga kesulitan mencari rute evakuasi.

### 1.2 Solusi

SUAR adalah aplikasi mitigasi bencana berbasis pendekatan *offline-first* yang menggabungkan pemodelan bahaya seismik di sisi server dengan penyimpanan peta dan panduan keselamatan secara lokal di perangkat Android:

- **Sistem Peringatan Dini (EWS) Berbasis Lokasi dan OpenQuake:** Memantau data BMKG secara berkala, menghitung estimasi intensitas guncangan (MMI) per perangkat menggunakan model GMPE OpenQuake serta faktor tanah $V_{s30}$, dan menyaring notifikasi darurat.
- **Triage AI dan Protokol Mitigasi Lokal:** Menghasilkan rekomendasi tindakan (`EVAKUASI` atau `BERLINDUNG`) melalui Google Gemini dengan cadangan aturan lokal berbasis protokol BMKG, BNPB, dan KemenPUPR saat luring.
- **Peta Risiko dan Navigasi Evakuasi Luring:** Menyimpan ubin peta (*map tiles*) serta rute jalan kaki ke dataran tinggi aman secara otomatis sebelum koneksi terputus.

### 1.3 Target Pengguna

Masyarakat di wilayah rawan gempa bumi dan tsunami, dengan cakupan utama data zona merah tsunami dan posko evakuasi saat ini di wilayah Jawa dan Bali (khususnya studi kasus data posko Bantul, Daerah Istimewa Yogyakarta).

---

## 2. Tujuan dan Kriteria Keberhasilan

| ID | Tujuan | Indikator Verifikasi di Sistem |
|---|---|---|
| G1 | Mencegah peringatan ganda dan salah sasaran | Deduplikasi hash SHA-256 pada data BMKG serta pengiriman FCM hanya untuk perangkat dengan estimasi $\text{MMI} \ge 5.0$ atau berada di zona merah tsunami dalam radius jangkauan. |
| G2 | Memberi instruksi keselamatan yang jelas saat darurat | Halaman alert menampilkan status tindakan, parameter gempa, dan daftar langkah yang dapat dibaca tanpa internet. |
| G3 | Menjaga peta dan rute tetap tersedia saat luring | Sistem mengunduh ubin peta via FMTC dan menyimpan rute evakuasi ke `SharedPreferences` saat berada di zona risiko atau saat simulasi/alert aktif. |
| G4 | Menyediakan sarana uji coba dan demonstrasi | Tersedia panel simulasi skenario EWS dan simulator peta interaktif di aplikasi client. |

---

## 3. Ruang Lingkup Fitur

### 3.1 Cloud Backend (NestJS + PostgreSQL/PostGIS)

1. **Polling dan Deduplikasi BMKG:** Menarik data gempa dari API BMKG setiap 30 detik (`@Interval(30000)`), menghitung hash SHA-256 (`DateTime` + `Coordinates`), dan menyimpan riwayat ke tabel `earthquake_alerts`.
2. **Klasifikasi Tektonik Slab2 dan Perhitungan Bahaya:** Mengambil kedalaman (`slab2_depth_raster`) dan ketidakpastian (`slab2_unc_raster`) dari PostGIS untuk mengklasifikasikan gempa menjadi `shallow_crustal`, `subduction_interface`, atau `subduction_intraslab`, lalu meneruskan daftar perangkat terdampak ke microservice OpenQuake. Jika microservice tidak terjangkau, sistem beralih ke perhitungan radius dinamis.
3. **Manajemen Perangkat dan Lookup $V_{s30}$:** Mendaftarkan token FCM, lokasi rumah, dan lokasi aktif terakhir perangkat (`user_devices`), sekaligus mengambil nilai $V_{s30}$ dari raster `vs30_soil_raster` (nilai bawaan `270.0` m/s jika di luar cakupan).
4. **Layanan Zona Merah Tsunami dan Posko Evakuasi:** Menyediakan pengecekan Point-in-Polygon zona bahaya tsunami (`tsunami_hazard_polygons`), endpoint GeoJSON dengan caching `ETag`, ubin peta SVG/MVT, serta data posko evakuasi (`shelters`) dengan data awal BPBD Bantul (TPS/TPA).

### 3.2 Microservice Bahaya Seismik (FastAPI + OpenQuake)

1. **Kalkulasi GMPE dan MMI:** Menghitung Peak Ground Acceleration (PGA) menggunakan `BooreEtAl2014` (shallow crustal), `AbrahamsonEtAl2015SInter` (subduction interface), dan `AbrahamsonEtAl2015SSlab` (subduction intraslab), lalu mengonversinya ke skala MMI menggunakan persamaan Wald et al. (1999) yang dibatasi pada rentang `[1.0, 12.0]`.
2. **Keamanan dan Keep-Alive:** Melindungi endpoint `POST /calculate-hazard` dengan header `X-API-Key` (apabila `OPENQUAKE_API_KEY` dikonfigurasi) dan menyediakan `GET /health` untuk pemantauan status.

### 3.3 Aplikasi Mobile Android (Flutter + Riverpod)

1. **Onboarding dan Profil Keselamatan:** Memandu pengguna memberi izin lokasi dan pengecualian optimasi baterai, lalu mencatat nama, jenis tempat tinggal, kebutuhan khusus, serta koordinat rumah.
2. **Pemantauan Ancaman dan Triage AI:** Mengambil data gempa terbaru dari backend SUAR (dengan fallback langsung ke `autogempa.json` BMKG dan data luring bawaan), memeriksa status zona merah InaRISK BNPB, memfilter signifikansi berdasarkan magnitudo dan jarak, serta menyusun panduan tindakan melalui Google Gemini atau aturan lokal (`assets/json/protokol_mitigasi.json`).
3. **Peta Risiko dan Rute Evakuasi Luring:** Menampilkan peta gempa dirasakan BMKG (`gempadirasakan.json`), mengunduh peta sekitar pengguna secara otomatis saat terdeteksi berada di zona merah selama 15 detik (*geofence dwell*) atau saat status `EVAKUASI`, serta mencari rute jalan kaki ke area elevasi `> 5` meter yang tidak memotong sungai dataran rendah (menggunakan OpenRouteService dan Overpass API).
4. **Sumber Daya Darurat dan Simulator:** Menyediakan daftar nomor darurat, panduan P3K bencana, pengelola cache peta luring, serta layar pengujian EWS dan simulator episentrum interaktif.

---

## 4. Batasan dan Ruang Lingkup di Luar Rilis v1.0

Fitur berikut tidak termasuk dalam implementasi v1.0 saat ini:

- Komunikasi chat peer-to-peer berbasis mesh (Bluetooth / Wi-Fi Direct) antar perangkat; paket `nearby_connections` ada di `pubspec.yaml`, namun modul chat belum diimplementasikan.
- Rilis produksi iOS, desktop, atau web (fokus utama pada Android).
- Sistem autentikasi akun pengguna (registrasi menggunakan `deviceId` UUID v4 per perangkat).
- Fitur edit profil lanjutan, panduan darurat lengkap, dan bantuan teknis pada layar Profil (saat ini masih berupa placeholder).

---

## 5. Arsitektur dan Teknologi

| Komponen | Teknologi Utama |
|---|---|
| Mobile Client | Flutter (Dart `^3.10.4`), `flutter_riverpod` (`^3.3.1`), `go_router` (`^17.1.0`), `flutter_map` (`^8.2.2`), `flutter_map_tile_caching` (`^10.1.1`), `geolocator`, `workmanager`, `firebase_messaging`, `google_generative_ai` |
| Cloud Backend | NestJS 11 (`@nestjs/common ^11.0.1`), TypeORM (`^1.0.0`), PostgreSQL + PostGIS, `@nestjs/schedule`, `@nestjs/swagger`, `firebase-admin` |
| Seismic Microservice | Python 3.10+, FastAPI, Uvicorn, `openquake.engine`, NumPy, Pydantic, Gradio |
| Layanan Eksternal | BMKG Open Data TEWS, InaRISK BNPB ArcGIS REST, OpenRouteService, OpenStreetMap, Overpass API, Google Gemini API |

---

## 6. Risiko Teknis dan Mitigasi

| Risiko | Dampak | Strategi Mitigasi pada Sistem |
|---|---|---|
| Microservice OpenQuake tidak aktif atau mengalami *cold-start* | Perhitungan PGA/MMI gagal | Backend mengirim ping berkala ke `/health` setiap siklus polling 30 detik dan memiliki fallback ke perhitungan radius dinamis. |
| Koneksi internet pengguna terputus saat bencana | Peta dan layanan AI daring tidak dapat diakses | Aplikasi memakai ubin peta dan rute hasil unduhan FMTC/`SharedPreferences` serta beralih ke protokol mitigasi lokal dari berkas JSON aset. |
| Pembatasan proses latar belakang oleh OS Android | Polling berkala `Workmanager` tertunda | Aplikasi meminta pengecualian optimasi baterai saat onboarding dan mengandalkan push notification FCM untuk peringatan prioritas tinggi. |
| Banyaknya panggilan eksternal saat mencari rute evakuasi | Pencarian rute melambat atau gagal akibat batas kuota | Sistem menyertakan garis rute fallback langsung ke dataran yang lebih tinggi jika OpenRouteService gagal merespons. |
