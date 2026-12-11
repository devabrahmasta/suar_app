<div align="center">
  <img src="frontend/assets/images/suar_logo.png" alt="SUAR Logo" width="120" style="border-radius: 24px; margin-bottom: 16px;"/>

  # SUAR (Sistem Ubiquitous Adaptif Respons)
  ### *Tetap Menyala Saat Segalanya Padam*

  **Monorepo aplikasi mitigasi bencana *offline-first* dengan pemodelan bahaya seismik OpenQuake GMPE, data tanah $V_{s30}$, triage AI, navigasi evakuasi luring, dan pemantauan latar belakang.**

  [![Flutter](https://img.shields.io/badge/Flutter-3.10%2B-%2302569B.svg?style=for-the-badge&logo=Flutter&logoColor=white)](https://flutter.dev)
  [![Dart](https://img.shields.io/badge/Dart-3.10%2B-%230175C2.svg?style=for-the-badge&logo=Dart&logoColor=white)](https://dart.dev)
  [![NestJS](https://img.shields.io/badge/NestJS-11.x-E0234E?style=for-the-badge&logo=nestjs&logoColor=white)](https://nestjs.com)
  [![FastAPI](https://img.shields.io/badge/FastAPI-Latest-009688?style=for-the-badge&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com)
  [![OpenQuake](https://img.shields.io/badge/OpenQuake-Engine-orange?style=for-the-badge)](https://www.globalquakemodel.org)
  [![PostGIS](https://img.shields.io/badge/PostGIS-Spatial_DB-336791?style=for-the-badge&logo=postgresql&logoColor=white)](https://postgis.net)
  [![Platform](https://img.shields.io/badge/Platform-Android-green?style=for-the-badge&logo=android)](https://www.android.com)

  ---

  ### [Unduh Aplikasi (APK) Rilis Terbaru](https://drive.google.com/drive/folders/1NNJlm1PrmNcebeoa7-MFdydZu_QjBkW9?usp=sharing)
  *(Tautan folder Google Drive untuk mengunduh berkas APK Android SUAR)*

</div>

---

## Daftar Isi
1. [Tentang SUAR](#tentang-suar)
2. [Fitur Utama Sistem](#fitur-utama-sistem)
3. [Arsitektur Monorepo dan Alur Data](#arsitektur-monorepo-dan-alur-data)
4. [Teknologi yang Digunakan](#teknologi-yang-digunakan)
5. [Struktur Direktori Monorepo](#struktur-direktori-monorepo)
6. [Panduan Memulai](#panduan-memulai)
7. [Dokumentasi API dan Autentikasi](#dokumentasi-api-dan-autentikasi)
8. [Panel Developer dan Simulasi Pengujian](#panel-developer-dan-simulasi-pengujian)
9. [Tim dan Kredit Data](#tim-dan-kredit-data)

---

## Tentang SUAR

**SUAR** dibangun untuk menjembatani waktu antara terjadinya gempa bumi atau tsunami dan tindakan penyelamatan diri. Saat jaringan seluler terganggu atau mati setelah bencana, warga tetap membutuhkan panduan keselamatan dan rute evakuasi tanpa bergantung pada koneksi internet.

Aplikasi ini dikembangkan untuk **IDCamp Dicoding Challenge 2026** dengan tema *"Small Apps for Big Preparedness"*. Spesifikasi kebutuhan produk tercatat pada [SUAR_PRD.md](./SUAR_PRD.md).

---

## Fitur Utama Sistem

### 1. Pemodelan Bahaya Seismik OpenQuake dan Amplifikasi Tanah $V_{s30}$
- **Klasifikasi Tektonik Spasial (Slab2):** Backend mengambil kedalaman subduksi (`slab2_depth_raster`) dan ketidakpastian (`slab2_unc_raster`) dari PostGIS, lalu mengklasifikasikan sumber gempa dalam rentang $\pm 1\sigma$ (dengan cadangan batas kedalaman statis `< 30` km, `30-60` km, `> 60` km):
  - **Active Shallow Crustal:** Menggunakan GMPE `BooreEtAl2014`.
  - **Subduction Interface:** Menggunakan GMPE `AbrahamsonEtAl2015SInter`.
  - **Subduction Intraslab:** Menggunakan GMPE `AbrahamsonEtAl2015SSlab`.
- **Amplifikasi Tanah Situs ($V_{s30}$):** Nilai kecepatan gelombang geser 30 meter teratas ($V_{s30}$) diambil dari raster `vs30_soil_raster` di PostGIS menggunakan `ST_Value` (nilai bawaan `270.0` m/s jika di luar cakupan raster).
- **Konversi MMI (Wald et al. 1999):** Microservice mengonversi nilai PGA ($g$) ke Gal ($\text{cm/s}^2$) dengan pengali `980.665`, lalu menghitung skala MMI:
  $$\text{MMI} = 3.66 \log_{10}(\text{PGA}_{\text{gal}}) - 1.66$$
  Hasil MMI dibatasi pada rentang `[1.0, 12.0]`.
- **Penyaringan Alarm dan Fallback:** Notifikasi FCM dikirim untuk perangkat dengan $\text{MMI} \ge 5.0$ atau perangkat di zona merah tsunami dalam radius jangkauan. Jika microservice tidak terjangkau, backend beralih ke perhitungan radius dinamis berdasarkan magnitudo, kedalaman, dan potensi tsunami.

### 2. AI Triage dan Pemantauan EWS
- **Polling BMKG:** Backend NestJS memantau API BMKG setiap 30 detik dan melakukan deduplikasi menggunakan hash SHA-256 (`DateTime` + `Coordinates`).
- **Triage AI dan Protokol Lokal:** Aplikasi client menggunakan Google Gemini (`google_generative_ai`) untuk menyusun instruksi keselamatan berdasarkan profil pengguna, kondisi lokasi, dan berkas protokol resmi [protokol_mitigasi.json](./frontend/assets/json/protokol_mitigasi.json). Jika kunci API kosong atau koneksi terputus, aplikasi memakai aturan fallback lokal dari protokol yang sama.

### 3. Peta Risiko dan Navigasi Evakuasi Luring
- **Peta Risiko Gempa Terkini:** Menampilkan daftar dan titik gempa dirasakan dari API BMKG (`gempadirasakan.json`) lengkap dengan panel detail.
- **Just-In-Time (JIT) Geofence Caching:** Saat pengguna berada di zona merah tsunami InaRISK selama 15 detik atau saat status `EVAKUASI` aktif, aplikasi mengunduh ubin peta via `flutter_map_tile_caching` (FMTC) dan menyimpan rute evakuasi secara lokal.
- **Pencarian Rute ke Dataran Tinggi:** Mencari titik aman pada 8 arah mata angin dengan elevasi `> 5` meter di luar zona merah InaRISK, melakukan *snapping* ke jalur jalan kaki OpenRouteService (ORS), dan memeriksa keberadaan sungai dataran rendah lewat Overpass API.

### 4. Pemantauan Latar Belakang dan Mitigasi Cold-Start
- **Background Polling:** `Workmanager` memeriksa data gempa secara berkala di latar belakang sebagai lapis pengaman tambahan selain push notification FCM.
- **Automated Keep-Alive Ping:** Backend NestJS mengirim ping ke endpoint `/health` milik microservice OpenQuake di setiap siklus polling untuk menjaga layanan tetap aktif.

---

## Arsitektur Monorepo dan Alur Data

SUAR memisahkan tanggung jawab ke dalam tiga aplikasi utama dan satu basis data spasial:

```mermaid
flowchart TD
    subgraph ClientLayer[Mobile App - Flutter]
        UI[Home, Alert & EWS Simulator]
        RiskMap[Risk Map BMKG]
        Nav[Offline Navigation & FMTC Cache]
    end

    subgraph BackendLayer[Cloud Server - NestJS]
        Poller[BMKG EWS Poller]
        Dedup[SHA-256 Deduplicator]
        AlertSvc[Alerts Service]
        UserSvc[Users Service & Vs30 Lookup]
    end

    subgraph MicroserviceLayer[Python Microservice - FastAPI]
        OQEngine[OpenQuake Hazard Engine]
        SlabClassifier[Slab2 Tectonic Classifier]
        GMPE[Boore / Abrahamson GMPE]
        Wald[Wald 1999 MMI Converter]
    end

    subgraph DBLayer[Database Spasial - PostgreSQL / PostGIS]
        UserDev[(user_devices)]
        Vs30Raster[(vs30_soil_raster)]
        SlabRaster[(slab2_depth_raster & slab2_unc_raster)]
    end

    Poller -->|Fetch BMKG API| Dedup
    Dedup -->|Process Alert| AlertSvc
    AlertSvc -->|ST_Value Lookup| SlabRaster
    UserSvc -->|ST_Value Lookup| Vs30Raster
    AlertSvc -->|POST /calculate-hazard| SlabClassifier
    SlabClassifier --> GMPE --> Wald --> OQEngine
    OQEngine -->|Return PGA & MMI| AlertSvc
    AlertSvc -->|Filter MMI >= 5.0 / Red Zone & FCM| UI
    UI --> RiskMap
    UI --> Nav
```

---

## Teknologi yang Digunakan

| Komponen | Teknologi / Library Utama | Fungsi Utama |
|---|---|---|
| **Mobile Frontend** | Flutter, Dart `^3.10.4`, `flutter_riverpod` (`^3.3.1`), `go_router` (`^17.1.0`) | Antarmuka pengguna, state management, navigasi deklaratif |
| **Peta dan Navigasi** | `flutter_map` (`^8.2.2`), `flutter_map_tile_caching` (`^10.1.1`), `latlong2`, `geolocator` | Rendering peta interaktif, caching tile luring, pelacakan GPS |
| **Integrasi AI** | `google_generative_ai` (`^0.4.7`) | Penyusunan rekomendasi tindakan darurat dari protokol mitigasi |
| **Cloud Backend** | NestJS 11 (`^11.0.1`), TypeORM (`^1.0.0`), Swagger UI, `firebase-admin` | Server EWS, pengiriman FCM, penyedia REST API dan tile tsunami |
| **Database Spasial** | PostgreSQL + PostGIS (Supabase / Docker) | Penyimpanan data perangkat, shelter, dan kueri spasial (`ST_DWithin`, `ST_Value`, `ST_Contains`) |
| **Seismic Microservice** | FastAPI, Uvicorn, `openquake.engine`, NumPy, Pydantic, Gradio | Kalkulasi GMPE dan konversi intensitas MMI |

---

## Struktur Direktori Monorepo

- [frontend/](./frontend): Aplikasi client Android berbasis Flutter ([README Frontend](./frontend/README.md))
- [backend/](./backend): Cloud backend server berbasis NestJS dan TypeORM ([README Backend](./backend/README.md))
- [openquake-microservice/](./openquake-microservice): Microservice Python FastAPI dan OpenQuake ([README Microservice](./openquake-microservice/README.md))
  - `app.py`: Entry point FastAPI (`GET /health`, `POST /calculate-hazard`) dan antarmuka root Gradio
  - `requirements.txt`: Daftar dependensi Python
  - `verify_db_setup.py`: Skrip diagnostik koneksi PostGIS Supabase

---

## Panduan Memulai

### Prasyarat
- Dart SDK `^3.10.4` dan Flutter SDK yang kompatibel
- Node.js `^18.0.0` atau `^20.0.0`
- Python `^3.10.0`
- Docker dan Docker Compose (atau database PostgreSQL + PostGIS di Supabase)

### 1. Menjalankan Python OpenQuake Microservice

```bash
cd openquake-microservice
python -m venv venv

# Aktifkan venv (Windows):
venv\Scripts\activate
# Aktifkan venv (Linux/macOS):
# source venv/bin/activate

pip install -r requirements.txt
uvicorn app:app --host 127.0.0.1 --port 8000 --reload
```
Microservice aktif pada `http://127.0.0.1:8000`.

### 2. Menjalankan NestJS Backend dan Database

```bash
cd backend
npm install

# Jalankan PostGIS via Docker (jika tidak menggunakan Supabase):
docker compose up -d

# Salin berkas .env dan atur kredensial:
cp .env.example .env

# Jalankan server development:
npm run start:dev

# Jalankan unit test:
npm run test
```
Server NestJS Backend aktif pada `http://localhost:3000`.

### 3. Menjalankan Aplikasi Flutter

```bash
cd frontend
flutter pub get

# Buat berkas .env di folder frontend/ (diabaikan oleh .gitignore) berisi:
# GEMINI_API_KEY, ORS_API_KEY, BACKEND_URL, dan opsional GEMINI_MODEL

flutter run --dart-define-from-file=.env
```

### 4. Skrip Verifikasi Database Supabase

Untuk memeriksa koneksi PostgreSQL Supabase, ekstensi PostGIS, serta keberadaan tabel raster dan point grid:

```bash
cd openquake-microservice
python verify_db_setup.py "postgresql://postgres.xxx:password@aws-1-ap-southeast-2.pooler.supabase.com:5432/postgres"
```

---

## Dokumentasi API dan Autentikasi

### Swagger UI Backend
- **Produksi:** [https://lintangnv-suar-backend.hf.space/api/docs](https://lintangnv-suar-backend.hf.space/api/docs)
- **Lokal:** `http://localhost:3000/api/docs`

### Autentikasi Antar-Service
Komunikasi antara backend NestJS dan OpenQuake Microservice menggunakan header HTTP berikut apabila `OPENQUAKE_API_KEY` dikonfigurasi di environment kedua layanan:
```http
X-API-Key: <OPENQUAKE_API_KEY>
```

---

## Panel Developer dan Simulasi Pengujian

SUAR menyediakan layar pengujian EWS yang dapat diakses dari menu **EWS Simulator (Testing)** pada halaman Profil:

- **Skenario Pengujian EWS (Testing Screen):** Memicu skenario tsunami kritis, gempa ringan darat, simulasi unduh peta zona merah, polling manual backend, dan sinkronisasi GPS paksa.
- **Simulator Gempa Spasial (Interactive Simulator):** Memilih titik episentrum langsung di peta, mengatur magnitudo, kedalaman, dan potensi tsunami, lalu melihat status apakah lokasi pengguna berada di dalam atau di luar radius dampak.

---

## Tim dan Kredit Data

| Kontributor | Peran Utama | Tanggung Jawab |
|---|---|---|
| **Waladi Lintang Novianto** | Backend & Microservice Developer | Pengembangan backend NestJS, integrasi OpenQuake Microservice, kueri spasial PostGIS, dan polling BMKG. |
| **Pande Made Deva Brahmasta** | Frontend & Mobile Developer | Perancangan state management Riverpod, navigasi GoRouter, peta luring FMTC, integrasi Gemini AI, dan simulator EWS. |
| **Grace Rianty Butar Butar** | UI/UX Designer | Riset kebutuhan pengguna darurat, desain antarmuka, penyusunan skema warna, dan alur UX. |

**Kredit Sumber Data:** Data gempa bumi bersumber dari **BMKG Open Data**. Layer risiko bersumber dari **InaRISK BNPB**. Model subduksi menggunakan **USGS Slab2**. Perhitungan GMPE didukung oleh **OpenQuake (GEM Foundation)**. Peta dasar dilayani oleh kontributor **OpenStreetMap**.
