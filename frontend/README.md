# SUAR Mobile App (Flutter Client)

**Aplikasi mobile mitigasi bencana *offline-first* dengan triage AI, peta risiko BMKG, dan navigasi evakuasi luring.**

[![Flutter](https://img.shields.io/badge/Flutter-3.10%2B-%2302569B.svg?style=for-the-badge&logo=Flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.10%2B-%230175C2.svg?style=for-the-badge&logo=Dart&logoColor=white)](https://dart.dev)
[![Riverpod](https://img.shields.io/badge/Riverpod-3.x-blue?style=for-the-badge)](https://riverpod.dev)
[![GoRouter](https://img.shields.io/badge/GoRouter-17.x-green?style=for-the-badge)](https://pub.dev/packages/go_router)

---

## Ringkasan

Aplikasi **SUAR Mobile** dirancang untuk situasi darurat gempa bumi dan tsunami ketika jaringan seluler dan internet berisiko terganggu. Aplikasi menyimpan peta dan rute evakuasi secara lokal sebelum koneksi terputus, serta menyediakan panduan tindakan darurat berbasis protokol resmi.

---

## Fitur Utama Client

### 1. AI Triage dan Sistem Peringatan Dini (EWS)
- **Pengambilan Data Gempa Hybrid:** Mengutamakan data dari endpoint backend `/alerts/latest`, lalu beralih ke API BMKG (`autogempa.json`) dan data luring bawaan apabila backend tidak terjangkau.
- **Google Gemini AI Triage:** Menganalisis data gempa, status zona merah InaRISK, posisi, kecepatan gerak, dan profil pengguna untuk menyusun langkah tindakan dari berkas protokol [protokol_mitigasi.json](./assets/json/protokol_mitigasi.json).
- **Cadangan Protokol Lokal:** Jika API key kosong atau internet mati, `GeminiTriageService` menyusun status `EVAKUASI` atau `BERLINDUNG` secara lokal berdasarkan protokol yang sama.

### 2. Peta Risiko dan Simulasi EWS
- **Peta Risiko Gempa BMKG (`RiskMapScreen`):** Menampilkan daftar gempa dirasakan BMKG (`gempadirasakan.json`) beserta penanda lokasi pada peta interaktif.
- **Panel Simulator EWS (`EwsTestingScreen` & `EwsInteractiveSimulatorScreen`):** Menyediakan skenario pengujian notifikasi latar belakang, pemicu polling backend, dan simulator episentrum interaktif di peta.

### 3. Navigasi Evakuasi Luring dan JIT Caching
- **Geofence Tile Caching (`GeofenceNotifier`):** Mengunduh ubin peta via `flutter_map_tile_caching` (FMTC) dan menyimpan rute evakuasi ke `SharedPreferences` saat pengguna berada di zona merah InaRISK selama 15 detik atau saat status `EVAKUASI` aktif.
- **Pencarian Rute ke Dataran Tinggi (`SmartEvacuationService`):** Menguji 8 arah mata angin di luar zona merah InaRISK dengan elevasi `> 5` meter, melakukan *snapping* ke rute jalan kaki OpenRouteService (ORS), dan mengecek sungai dataran rendah melalui Overpass API.

### 4. Pemantauan Latar Belakang dan Sumber Daya Darurat
- **Background Polling:** `Workmanager` menjalankan pengecekan gempa berkala di latar belakang setiap 15 menit saat jaringan tersedia.
- **Sumber Daya Luring:** Menyediakan halaman nomor darurat, panduan P3K bencana, dan pengelola cache peta luring.

---

## Arsitektur dan Struktur Kode

```text
frontend/lib/
├── core/
│   ├── router/                  # Konfigurasi GoRouter (app_router.dart) dan shell navigasi
│   ├── services/                # BackgroundService, NotificationService, SuarBackendService
│   ├── theme/                   # AppColors dan AppTheme
│   ├── utils/                   # Helper teks alert dan inisial nama
│   └── widgets/                 # Komponen UI bersama (IconCircleBadge, NetworkStatusChip)
├── features/
│   ├── ews_ai/                  # Layanan BMKG, InaRISK, lokasi, Gemini Triage, Home, Alert, Simulator
│   ├── map_evacuation/          # Peta evakuasi, FMTC cache, elevasi, sungai, ORS routing, RiskMap
│   ├── onboarding/              # Alur izin lokasi, optimasi baterai, dan formulir profil
│   ├── resources/               # Nomor darurat dan panduan P3K
│   └── user/                    # Model pengguna, penyimpanan lokal, dan halaman profil
├── firebase_options.dart        # Konfigurasi Firebase FlutterFire
└── main.dart                    # Entry point inisialisasi aplikasi
```

---

## Teknologi dan Dependensi Utama

- **Framework:** Flutter (Dart SDK `^3.10.4`)
- **State Management:** `flutter_riverpod` (`^3.3.1`)
- **Navigasi:** `go_router` (`^17.1.0`)
- **Peta dan Geospasial:** `flutter_map` (`^8.2.2`), `flutter_map_tile_caching` (`^10.1.1`), `latlong2` (`^0.9.1`), `geolocator` (`^14.0.2`)
- **AI dan Jaringan:** `google_generative_ai` (`^0.4.7`), `dio` (`^5.9.2`)
- **Latar Belakang dan Notifikasi:** `workmanager` (`^0.9.0+3`), `flutter_local_notifications` (`^21.0.0`), `firebase_messaging` (`^16.4.1`)

---

## Panduan Memulai

### 1. Prasyarat
- Flutter SDK dengan Dart `^3.10.4`
- Android Studio atau VS Code dengan ekstensi Flutter dan Dart
- Perangkat Android fisik untuk menguji GPS dan background task

### 2. Instalasi Dependensi
```bash
cd frontend
flutter pub get
```

### 3. Konfigurasi Environment Variables (`.env` via `--dart-define`)
Buat berkas `.env` di dalam direktori `frontend/` (tidak dibundel sebagai asset APK dan diabaikan oleh `.gitignore`):

```env
GEMINI_API_KEY=masukkan_api_key_google_gemini_anda
GEMINI_MODEL=gemini-3.5-flash-lite
GEMINI_FALLBACK_MODEL=gemini-2.5-flash
ORS_API_KEY=masukkan_api_key_openrouteservice_anda
BACKEND_URL=https://lintangnv-suar-backend.hf.space
```

### 4. Menjalankan Aplikasi
```bash
flutter run --dart-define-from-file=.env
```

---

## Pengujian dan Verifikasi

### Analisis Statis
```bash
flutter analyze
```

### Unit Testing
```bash
flutter test
```

### Build Android APK
```bash
flutter build apk --release --dart-define-from-file=.env
```
Berkas APK hasil kompilasi tersimpan di `build/app/outputs/flutter-apk/app-release.apk`.
