---
title: suar-backend
sdk: docker
pinned: false
---

# SUAR EWS Backend (NestJS Cloud Server)

**Cloud backend NestJS untuk pemrosesan sinyal kebencanaan, polling BMKG, kueri spasial PostGIS, integrasi OpenQuake, dan pengiriman push notification FCM.**

---

## Ringkasan

Backend SUAR memantau API BMKG secara berkala, menyaring gempa yang berdampak ke wilayah Jawa dan Bali, menghitung estimasi intensitas guncangan (MMI) melalui OpenQuake Hazard Microservice, serta mengirimkan notifikasi darurat melalui Firebase Cloud Messaging (FCM). Layanan ini juga menyediakan endpoint zona merah tsunami dan data posko evakuasi.

---

## Konstanta Ambang EWS

Konstanta ambang statis yang dikonfigurasi pada `AlertsService` (`src/alerts/alerts.service.ts`):

```typescript
public static readonly MIN_MAGNITUDE_EWS = 5.0;
public static readonly MAX_DEPTH_EWS = 300.0;
public static readonly TSUNAMI_MIN_MAGNITUDE = 6.5;
public static readonly TSUNAMI_MAX_DEPTH = 100.0;
```

---

## Fitur Utama Backend

- **Polling BMKG dan Deduplikasi:** Mengambil data dari API BMKG setiap 30 detik (`@Interval(30000)`) dan mencegah duplikasi alert menggunakan hash SHA-256 (`DateTime` + `Coordinates`).
- **Integrasi OpenQuake Hazard Engine:** Mengambil data kedalaman dan ketidakpastian subduksi dari `slab2_depth_raster` dan `slab2_unc_raster`, menyaring perangkat kandidat dengan `ST_DWithin`, mengirim permintaan `POST /calculate-hazard` (dengan header `X-API-Key`), lalu mengirim FCM untuk perangkat dengan $\text{MMI} \ge 5.0$. Jika microservice gagal merespons, backend memakai perhitungan radius dinamis.
- **Notifikasi Zona Merah Tsunami:** Menghitung radius jangkauan tsunami (`getTsunamiReachRadius`, `250` km hingga `1.200` km) dan mengirim `TSUNAMI_EVACUATION_ALERT` ke perangkat dengan `isRedZone = true` di dalam radius tersebut.
- **Pendaftaran Perangkat dan Lookup $V_{s30}$:** Menyimpan token FCM, lokasi rumah, lokasi aktif terakhir, serta mengambil nilai $V_{s30}$ dari `vs30_soil_raster` (fallback `270.0` m/s).
- **GeoJSON dan Tile Server Tsunami:** Menyajikan aset GeoJSON Jawa-Bali (`/tsunami/geojson/jawa-bali`) dengan header `ETag` (`304 Not Modified`), pengecekan Point-in-Polygon (`/tsunami/check`, `/tsunami/verify-location`), serta tile SVG dan MVT PBF (`/tsunami/tile/:z/:x/:y.svg`, `/tsunami/tile/:z/:x/:y.pbf`).
- **Manajemen Posko Evakuasi:** Mengelola data posko TPS/TPA (`/shelters`) dengan data awal BPBD Bantul (`titik_evakuasi_bantul_fixed.json`).
- **Dokumentasi Swagger UI:** Tersedia pada `/api/docs`.

---

## Kueri Spasial PostGIS

### 1. Lookup Amplifikasi $V_{s30}$ (`users.service.ts`)
```sql
SELECT ST_Value(rast, ST_SetSRID(ST_Point($1, $2), 4326)) AS vs30
FROM vs30_soil_raster
WHERE ST_Intersects(rast, ST_SetSRID(ST_Point($1, $2), 4326))
LIMIT 1;
```
Parameter `$1` adalah `longitude` dan `$2` adalah `latitude`. Jika koordinat di luar cakupan raster atau kueri gagal, layanan mengembalikan nilai bawaan `270.0` m/s.

### 2. Pengecekan Zona Merah Tsunami (`tsunami.service.ts`)
```sql
SELECT EXISTS (
  SELECT 1 FROM tsunami_hazard_polygons
  WHERE ST_Contains(geom, ST_SetSRID(ST_Point($1, $2), 4326))
) AS is_red_zone;
```

---

## Teknologi yang Digunakan

- **Framework:** NestJS 11 (`@nestjs/common ^11.0.1`)
- **ORM dan Database:** TypeORM (`^1.0.0`) dan PostgreSQL + PostGIS
- **Push Notification:** Firebase Admin SDK (`firebase-admin`)
- **Dokumentasi API:** `@nestjs/swagger`
- **Containerization:** Docker dan Docker Compose

---

## Ringkasan Endpoint Utama

| Method | Endpoint | Deskripsi |
|---|---|---|
| `GET` | `/health` (atau `/system/health`) | Laporan kesehatan server, database, memori, dan microservice |
| `GET` | `/system/ping-microservice` | Ping langsung ke endpoint `/health` OpenQuake Microservice |
| `POST` | `/devices/register` (alias `/users/register-device`) | Mendaftarkan atau memperbarui token FCM dan lokasi rumah |
| `POST` | `/devices/location` (alias `/users/update-location`) | Memperbarui lokasi aktif, status `isRedZone`, dan $V_{s30}$ |
| `GET` | `/alerts/latest` | Mengambil data gempa terakhir dari database |
| `POST` | `/alerts/trigger-poll` | Memicu polling BMKG secara manual |
| `POST` | `/alerts/simulate` | Menyimulasikan gempa kustom untuk pengujian EWS |
| `POST` | `/alerts/calculate-impact` | Menghitung jarak, estimasi MMI, dan status tsunami untuk titik tertentu |
| `GET` | `/shelters` | Mengambil daftar posko evakuasi (opsional `?type=TPS|TPA|ALL`) |
| `GET` | `/shelters/nearby` | Mencari posko aktif terdekat dalam radius tertentu |
| `POST` | `/shelters` | Mendaftarkan posko evakuasi baru |
| `POST` | `/shelters/seed` | Mengisi data awal posko BPBD Bantul |
| `PATCH` | `/shelters/:id/evacuees` | Memperbarui jumlah pengungsi di posko |
| `GET` | `/tsunami/geojson/jawa-bali` | Mengambil GeoJSON zona merah tsunami Jawa-Bali dengan `ETag` |
| `POST` | `/tsunami/verify-location` | Mengecek apakah koordinat berada di zona merah tsunami |
| `GET` | `/tsunami/check` | Versi GET pengecekan zona merah tsunami |
| `GET` | `/tsunami/tile/:z/:x/:y.svg` | Menghasilkan tile overlay SVG zona merah tsunami |
| `GET` | `/tsunami/tile/:z/:x/:y.pbf` | Menghasilkan Mapbox Vector Tile (MVT) zona merah tsunami |
