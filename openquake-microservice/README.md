---
title: SUAR OpenQuake Hazard Microservice
emoji: 🌋
colorFrom: red
colorTo: yellow
sdk: docker
app_port: 7860
pinned: false
---

# SUAR OpenQuake Hazard Microservice

**Microservice FastAPI stateless untuk perhitungan Ground Motion Prediction Equations (GMPE) dan konversi intensitas guncangan MMI menggunakan pustaka `openquake.hazardlib`.**

---

## Ringkasan

Microservice ini menerima parameter gempa bumi beserta daftar koordinat dan nilai $V_{s30}$ perangkat pengguna dari backend NestJS, lalu mengembalikan estimasi Peak Ground Acceleration (PGA dalam satuan $g$) serta Modified Mercalli Intensity (MMI) untuk setiap perangkat.

---

## Fitur Utama

- **Klasifikasi Wilayah Tektonik (Slab2 Boundary):**
  - Menentukan model GMPE berdasarkan parameter `region` yang dikirim backend, atau menghitungnya dari `slab2_depth` dan `slab2_unc` ($\pm 1\sigma$), dengan fallback batas kedalaman statis (`< 30` km, `30-60` km, `> 60` km).
  - **Shallow Crustal:** `BooreEtAl2014`
  - **Subduction Interface:** `AbrahamsonEtAl2015SInter`
  - **Subduction Intraslab:** `AbrahamsonEtAl2015SSlab`
- **Konversi Intensitas Wald et al. (1999):**
  - Mengonversi PGA ($g$) ke Gal ($\text{cm/s}^2$) dengan mengalikan `980.665`, lalu menghitung:
    $$\text{MMI} = 3.66 \log_{10}(\text{PGA}_{\text{gal}}) - 1.66$$
  - Nilai MMI dibatasi pada rentang `[1.0, 12.0]`.
- **Faktor Situs Tanah ($V_{s30}$):** Meneruskan nilai $V_{s30}$ masing-masing perangkat ke `RuptureContext` OpenQuake.
- **Autentikasi API Key dan Keep-Alive:** Endpoint `POST /calculate-hazard` memeriksa header `X-API-Key` jika variabel `OPENQUAKE_API_KEY` disetel di environment. Endpoint `GET /health` terbuka tanpa autentikasi untuk pengecekan status.

---

## Teknologi yang Digunakan

- **Python:** 3.10+
- **Framework:** FastAPI & Uvicorn
- **Seismic Engine:** `openquake.engine` (`openquake.hazardlib`)
- **Komputasi & Validasi:** NumPy, Pydantic
- **Antarmuka Root HF Space:** Gradio (`gr.mount_gradio_app`)

---

## Struktur Direktori

```text
openquake-microservice/
├── app.py                  # Entry point FastAPI dan mount Gradio
├── Dockerfile              # Konfigurasi container untuk port 7860
├── requirements.txt        # Daftar dependensi Python
├── .env.example            # Contoh variabel lingkungan
└── verify_db_setup.py      # Skrip diagnostik koneksi database PostGIS
```

---

## Panduan Memulai

### Prasyarat
- Python `3.10` atau lebih baru
- Virtual Environment (`venv`)

### Instalasi dan Menjalankan Lokal

```bash
cd openquake-microservice
python -m venv venv

# Windows:
venv\Scripts\activate
# Linux/macOS:
# source venv/bin/activate

pip install -r requirements.txt
uvicorn app:app --host 127.0.0.1 --port 8000 --reload
```

---

## Spesifikasi Endpoint API

### 1. Health Check
- **Endpoint:** `GET /health`
- **Autentikasi:** Tidak ada
- **Contoh Respons (200 OK):**
  ```json
  {
    "status": "ok",
    "message": "SUAR OpenQuake microservice is running"
  }
  ```

### 2. Hitung Bahaya Seismik
- **Endpoint:** `POST /calculate-hazard`
- **Header:**
  - `Content-Type: application/json`
  - `X-API-Key: <OPENQUAKE_API_KEY>` (wajib apabila `OPENQUAKE_API_KEY` disetel)
- **Contoh Request Body:**
  ```json
  {
    "eq_params": {
      "magnitude": 6.5,
      "depth": 25.0,
      "latitude": -7.79,
      "longitude": 110.36,
      "wilayah": "Yogyakarta",
      "potensi": "Tidak berpotensi tsunami",
      "slab2_depth": -35.5,
      "slab2_unc": 12.0
    },
    "users": [
      {
        "deviceId": "user_device_001",
        "latitude": -7.79,
        "longitude": 110.36,
        "vs30": 270.0
      }
    ]
  }
  ```
  *(Endpoint juga menerima alias `earthquake` dan `devices` sebagai pengganti `eq_params` dan `users`.)*
- **Contoh Respons (200 OK):**
  ```json
  [
    {
      "deviceId": "user_device_001",
      "pga": 0.2451,
      "mmi": 7.26
    }
  ]
  ```

---

## Skrip Diagnostik Database

`verify_db_setup.py` memeriksa koneksi PostgreSQL/Supabase, ekstensi `postgis` dan `postgis_raster`, serta tabel `user_devices`, `vs30_soil_raster`, `slab2_depth_raster`, `slab2_unc_raster`, `vs30_soil_points`, dan `slab2_points`:

```bash
python verify_db_setup.py "postgresql://user:password@host:5432/database"
```
