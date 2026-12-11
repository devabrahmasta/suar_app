# Kontrak API Backend SUAR

**Versi:** 1.0.0 (Diselaraskan dengan implementasi controller NestJS)  
**Target Pengguna:** Tim Frontend Mobile (Flutter) dan Pengujian Integrasi

---

## 1. Gambaran Umum dan Base URL

Backend SUAR dibangun dengan NestJS dan mengembalikan respons JSON langsung dari masing-masing controller (tanpa wrapper envelope global).

| Environment | Base URL | Keterangan |
|---|---|---|
| **Local Development** | `http://localhost:3000` | Server lokal NestJS atau Docker |
| **Cloud Backend (HF Spaces)** | `https://lintangnv-suar-backend.hf.space` | Deployment produksi backend |
| **OpenQuake Microservice** | `https://lintangnv-suar-openquake.hf.space` | Service-to-service kalkulasi PGA dan MMI |

### Header Standar
```http
Content-Type: application/json
Accept: application/json
```

---

## 2. Konvensi Geospasial

1. **Datum Koordinat:** WGS 84 (`EPSG:4326`).
2. **Format GeoJSON:** Array koordinat berurutan `[longitude, latitude]` sesuai RFC 7946.
3. **Optimasi Sinkronisasi Lokasi Client:** Aplikasi Flutter hanya mengirim `update-location` jika perangkat berpindah `>= 1000` meter atau waktu berlalu `>= 30` menit.

---

## 3. Spesifikasi Endpoint REST API

### Modul Sistem (`AppController`)

#### `GET /`
Mengembalikan informasi dasar layanan API.

#### `GET /health` (alias `GET /system/health`)
Mengembalikan status kesehatan backend, koneksi PostgreSQL, penggunaan memori, dan status OpenQuake Microservice:
```json
{
  "status": "ok",
  "timestamp": "2026-03-31T14:30:00.000Z",
  "uptimeSeconds": 120,
  "environment": "production",
  "database": {
    "status": "connected",
    "latencyMs": 12
  },
  "memory": {
    "heapUsedMb": 42.5,
    "heapTotalMb": 64.0,
    "rssMb": 98.2
  },
  "openquakeMicroservice": {
    "status": "online",
    "url": "http://localhost:8000/health"
  }
}
```

#### `GET /system/ping-microservice`
Memicu ping langsung ke `GET /health` milik OpenQuake Microservice dan mengembalikan `{ status, url, latencyMs, details }`.

---

### Modul Perangkat (`UsersController`)

#### `POST /devices/register` (alias `POST /users/register-device`)
Mendaftarkan atau memperbarui token FCM dan koordinat rumah perangkat.

- **Request Body:**
```json
{
  "deviceId": "c8a1b2c3-4d5e-6f7a-8b9c-0d1e2f3a4b5c",
  "fcmToken": "fcm_token_string_from_firebase",
  "homeType": "Rumah",
  "homeLatitude": -7.7956,
  "homeLongitude": 110.3695
}
```
- **Response `201 Created` (`UserDevice`):**
```json
{
  "id": "1a2b3c4d-5e6f-7a8b-9c0d-1e2f3a4b5c6d",
  "deviceId": "c8a1b2c3-4d5e-6f7a-8b9c-0d1e2f3a4b5c",
  "fcmToken": "fcm_token_string_from_firebase",
  "homeType": "Rumah",
  "homeLocation": {
    "type": "Point",
    "coordinates": [110.3695, -7.7956]
  },
  "lastLocation": null,
  "vs30": 270.0,
  "isRedZone": false,
  "lastActive": "2026-03-31T14:30:00.000Z",
  "createdAt": "2026-03-31T14:30:00.000Z",
  "updatedAt": "2026-03-31T14:30:00.000Z"
}
```

#### `POST /devices/location` (alias `POST /users/update-location`)
Memperbarui lokasi aktif perangkat, memperbarui $V_{s30}$, dan opsional mencatat flag `isRedZone`.

- **Request Body:**
```json
{
  "deviceId": "c8a1b2c3-4d5e-6f7a-8b9c-0d1e2f3a4b5c",
  "latitude": -7.0251,
  "longitude": 110.4208,
  "isRedZone": true
}
```
- **Response `201 Created`:** Mengembalikan objek `UserDevice` terbaru.
- **Response `404 Not Found`:**
```json
{
  "statusCode": 404,
  "message": "Perangkat dengan ID c8a1b2c3-... tidak ditemukan",
  "error": "Not Found"
}
```

---

### Modul Peringatan Gempa (`AlertsController`)

#### `GET /alerts/latest`
Mengambil record gempa terbaru berdasarkan `alertTime DESC` (atau `null` jika belum ada data).

- **Response `200 OK` (`EarthquakeAlert`):**
```json
{
  "id": "1a2b3c4d-5e6f-7a8b-9c0d-1e2f3a4b5c6d",
  "bmkgId": "4a7f21b9c8d3...",
  "magnitude": 6.8,
  "depth": "15 km",
  "wilayah": "95 km BaratDaya BANYUWANGI-JATIM",
  "potensi": "Berpotensi Tsunami",
  "epicenter": {
    "type": "Point",
    "coordinates": [114.22, -8.45]
  },
  "isBroadcasted": true,
  "alertTime": "2026-03-31T14:15:20.000Z",
  "createdAt": "2026-03-31T14:15:25.120Z",
  "updatedAt": "2026-03-31T14:15:25.120Z"
}
```

#### `POST /alerts/trigger-poll`
Memicu polling manual ke API BMKG.

- **Response `201 Created`:**
```json
{
  "success": true,
  "message": "BMKG Poll triggered manually"
}
```

#### `POST /alerts/simulate`
Menyimulasikan gempa kustom untuk menguji penyaringan spasial dan broadcast FCM.

- **Request Body:**
```json
{
  "magnitude": 7.2,
  "depth": "10",
  "latitude": -7.02,
  "longitude": 110.32,
  "potensi": "Berpotensi TSUNAMI di Pesisir Jawa Tengah",
  "wilayah": "25 km TimurLaut KOTA SEMARANG"
}
```
- **Response `201 Created`:**
```json
{
  "success": true,
  "alertId": "sim-uuid",
  "impactedCount": 14,
  "radiusInKm": 700
}
```

#### `POST /alerts/calculate-impact`
Menghitung jarak episentrum, estimasi MMI, dan status potensi tsunami terhadap koordinat pengguna untuk `earthquakeId` tertentu (`id` UUID atau `bmkgId`).

- **Request Body:**
```json
{
  "latitude": -7.7956,
  "longitude": 110.3695,
  "earthquakeId": "1a2b3c4d-5e6f-7a8b-9c0d-1e2f3a4b5c6d"
}
```
- **Response `201 Created`:**
```json
{
  "earthquakeId": "1a2b3c4d-5e6f-7a8b-9c0d-1e2f3a4b5c6d",
  "bmkgId": "4a7f21b9c8d3...",
  "magnitude": 6.8,
  "depth": "15 km",
  "wilayah": "Pesisir Selatan Jawa",
  "potensi": "Berpotensi tsunami",
  "isTsunamiPotential": true,
  "isUserInJawaBaliScope": true,
  "epicenter": { "latitude": -8.12, "longitude": 110.36 },
  "userLocation": { "latitude": -7.7956, "longitude": 110.3695 },
  "distanceKm": 36.11,
  "estimatedMmi": 6.4,
  "shakingLevel": "MODERATE",
  "alertTime": "2026-03-31T14:15:20.000Z"
}
```

---

### Modul Zona Merah Tsunami (`TsunamiController`)

#### `GET /tsunami/geojson/jawa-bali`
Mengirimkan GeoJSON zona merah tsunami Jawa-Bali dengan header `Content-Type: application/json`, `ETag`, dan `Cache-Control: public, max-age=604800`. Mengembalikan `304 Not Modified` jika header `If-None-Match` cocok dengan `ETag`.

#### `POST /tsunami/verify-location`
Mengecek apakah koordinat berada di dalam poligon `tsunami_hazard_polygons`.

- **Request Body:**
```json
{
  "latitude": -8.02,
  "longitude": 110.33
}
```
- **Response `201 Created`:**
```json
{
  "isRedZone": true,
  "hazardLevel": "HIGH",
  "location": { "latitude": -8.02, "longitude": 110.33 }
}
```

#### `GET /tsunami/check?latitude=-8.02&longitude=110.33`
Versi `GET` dari `POST /tsunami/verify-location` dengan format respons yang sama (`200 OK`).

#### `GET /tsunami/tile/:z/:x/:y.svg`
Mengembalikan tile SVG (`image/svg+xml`) zona merah tsunami dengan `Cache-Control: public, max-age=86400`.

#### `GET /tsunami/tile/:z/:x/:y.pbf`
Mengembalikan Mapbox Vector Tile (`application/x-protobuf`) zona merah tsunami dengan `Cache-Control: public, max-age=86400`.

---

### Modul Posko Evakuasi (`SheltersController`)

#### `GET /shelters?type=ALL`
Mengambil seluruh daftar posko evakuasi (filter `type`: `TPS`, `TPA`, atau `ALL`).

#### `GET /shelters/nearby?latitude=-7.97&longitude=110.28&radiusInKm=15&type=TPS`
Mencari posko berstatus `active` dalam radius kilometer (`default: 50` km) menggunakan PostGIS `ST_DWithin`.

#### `POST /shelters`
Mendaftarkan posko evakuasi baru dengan payload `name` (opsional), `latitude`, `longitude`, `type` (`TPS` | `TPA`), `capacity`, `status`, `notes`, dan `source`.

#### `POST /shelters/seed`
Mengisi data awal 19 titik evakuasi BPBD Bantul jika belum tersedia di database.

#### `PATCH /shelters/:id/evacuees`
Memperbarui `currentEvacuees` untuk posko tertentu.
- **Request Body:** `{ "count": 120 }`

---

## 4. Payload Push Notification FCM

Saat backend mengirim peringatan melalui `FirebaseService.sendPushNotification`, objek `data` pada pesan multicast berisi field string berikut:

```json
{
  "type": "TSUNAMI_EVACUATION_ALERT",
  "magnitude": "7.2",
  "depth": "10 km",
  "wilayah": "Pesisir Selatan Jawa",
  "potensi": "Berpotensi tsunami",
  "statusTindakan": "EVAKUASI TSUNAMI",
  "coordinates": "-8.12,110.36",
  "dateTime": "2026-03-31T14:15:20.000Z",
  "isSimulation": "false"
}
```
Nilai `type` adalah `TSUNAMI_EVACUATION_ALERT` atau `EARTHQUAKE_ALERT`, dan `statusTindakan` adalah `EVAKUASI TSUNAMI` atau `BERLINDUNG`.
