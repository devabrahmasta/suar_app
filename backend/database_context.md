# Konteks Skema Database PostgreSQL / PostGIS

Ringkasan tabel, ekstensi, dan indeks pada database PostGIS backend SUAR (disinkronkan dengan entity TypeORM saat ini).

## Tabel Utama

| Tabel | Kolom | Tipe | Nullable | Default / Catatan |
|---|---|---|---|---|
| `earthquake_alerts` | `id` | `uuid` | `NO` | `uuid_generate_v4()` (PK) |
| `earthquake_alerts` | `bmkg_id` | `character varying` | `YES` | Unique index |
| `earthquake_alerts` | `magnitude` | `numeric(3,1)` | `NO` | |
| `earthquake_alerts` | `depth` | `character varying` | `NO` | |
| `earthquake_alerts` | `wilayah` | `character varying` | `NO` | |
| `earthquake_alerts` | `potensi` | `character varying` | `NO` | |
| `earthquake_alerts` | `epicenter` | `geometry(Point, 4326)` | `NO` | Indeks spasial `GIST` |
| `earthquake_alerts` | `is_broadcasted` | `boolean` | `NO` | `false` |
| `earthquake_alerts` | `alert_time` | `timestamp without time zone` | `NO` | |
| `earthquake_alerts` | `created_at` | `timestamp without time zone` | `NO` | `now()` |
| `earthquake_alerts` | `updated_at` | `timestamp without time zone` | `NO` | `now()` |
| `shelters` | `id` | `uuid` | `NO` | `uuid_generate_v4()` (PK) |
| `shelters` | `name` | `character varying` | `YES` | |
| `shelters` | `type` | `character varying(10)` | `NO` | `'TPS'` (`TPS` / `TPA`), terindeks |
| `shelters` | `location` | `geometry(Point, 4326)` | `NO` | Indeks spasial `GIST` |
| `shelters` | `capacity` | `integer` | `YES` | `0` |
| `shelters` | `current_evacuees` | `integer` | `NO` | `0` |
| `shelters` | `status` | `character varying` | `NO` | `'active'` |
| `shelters` | `notes` | `text` | `YES` | |
| `shelters` | `source` | `character varying(100)` | `YES` | |
| `shelters` | `created_at` | `timestamp without time zone` | `NO` | `now()` |
| `shelters` | `updated_at` | `timestamp without time zone` | `NO` | `now()` |
| `user_devices` | `id` | `uuid` | `NO` | `uuid_generate_v4()` (PK) |
| `user_devices` | `device_id` | `character varying` | `NO` | Unique index |
| `user_devices` | `fcm_token` | `character varying` | `YES` | |
| `user_devices` | `homeLocation` | `geometry(Point, 4326)` | `YES` | Indeks spasial `GIST` |
| `user_devices` | `lastLocation` | `geometry(Point, 4326)` | `YES` | Indeks spasial `GIST` |
| `user_devices` | `home_type` | `character varying` | `YES` | |
| `user_devices` | `vs30` | `double precision` | `NO` | `270` |
| `user_devices` | `is_red_zone` | `boolean` | `YES` | `false` |
| `user_devices` | `last_active` | `timestamp without time zone` | `NO` | `CURRENT_TIMESTAMP` |
| `user_devices` | `created_at` | `timestamp without time zone` | `NO` | `now()` |
| `user_devices` | `updated_at` | `timestamp without time zone` | `NO` | `now()` |

## Tabel Spasial & Raster Referensi

| Tabel | Kolom | Tipe | Catatan |
|---|---|---|---|
| `tsunami_hazard_polygons` | `id` | `integer` | PK (`tsunami_hazard_polygons_id_seq`) |
| `tsunami_hazard_polygons` | `hazard_level` | `character varying` | Default `'HIGH'` |
| `tsunami_hazard_polygons` | `geom` | `geometry` | Indeks `GIST` (`idx_tsunami_hazard_geom`) |
| `vs30_soil_raster` | `rid`, `rast` | `integer`, `raster` | Indeks `GIST (st_convexhull(rast))` |
| `slab2_depth_raster` | `rid`, `rast` | `integer`, `raster` | Indeks `GIST (st_convexhull(rast))` |
| `slab2_unc_raster` | `rid`, `rast` | `integer`, `raster` | Indeks `GIST (st_convexhull(rast))` |

## Ekstensi Database

Ekstensi yang aktif di instance Supabase PostGIS: `pg_stat_statements` (`1.11`), `pgcrypto` (`1.3`), `plpgsql` (`1.0`), `postgis` (`3.3.7`), `postgis_raster` (`3.3.7`), `supabase_vault` (`0.3.1`), dan `uuid-ossp` (`1.1`).
