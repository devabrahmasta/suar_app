# Laporan Verifikasi Layanan Polling BMKG dan Deduplikasi SHA-256

**Modul:** Layanan Pengambilan Data BMKG (`AlertsService`)  
**Lingkungan Uji:** NestJS + Jest (unit test dengan mock repository dan mock `global.fetch`)

---

## 1. Ringkasan

Laporan ini mendokumentasikan mekanisme deduplikasi pada `AlertsService` yang mem-polling API BMKG setiap 30 detik (`@Interval(30000)`). Untuk mencegah penyimpanan data gempa ganda dan pengiriman push notification berulang, backend menghitung hash SHA-256 dari `DateTime` dan `Coordinates`.

Verifikasi dilakukan melalui unit test Jest termasuk simulasi 120 siklus polling secara berurutan pada berkas [bmkg-polling-verifier.spec.ts](./test/bmkg-polling-verifier.spec.ts) dan [alerts.service.spec.ts](./src/alerts/alerts.service.spec.ts).

---

## 2. Arsitektur Deduplikasi SHA-256

Identitas unik `bmkgId` dihitung secara deterministik menggunakan modul `crypto` Node.js:

$$\text{bmkgId} = \text{SHA256}(\text{DateTimeISO} + \text{"\_"} + \text{Coordinates})$$

```typescript
private generateUniqueBmkgId(
  dateTimeISO: string,
  coordinates: string,
): string {
  const rawString = `${dateTimeISO}_${coordinates}`;
  return crypto.createHash('sha256').update(rawString).digest('hex');
}
```

### Alur Deduplikasi
1. Backend memanggil `pollBmkg()` setiap 30 detik.
2. Hash `bmkgId` dihitung dari `DateTime` dan `Coordinates` payload BMKG.
3. Backend memeriksa apakah `bmkgId` sudah tersimpan di tabel `earthquake_alerts`.
4. Jika sudah ada, proses dilewati tanpa menyimpan record baru maupun mengirim FCM.
5. Jika belum ada, record baru disimpan dan diproses untuk penyaringan ambang batas serta pengiriman FCM.
6. Kolom `bmkg_id` pada entity `EarthquakeAlert` memiliki constraint `unique: true` sebagai pengaman di level database.

---

## 3. Hasil Simulasi 120 Siklus dan Suite Jest

Pada pengujian unit di [bmkg-polling-verifier.spec.ts](./test/bmkg-polling-verifier.spec.ts) dengan payload BMKG konstan yang diulang 120 kali dalam satu loop pengujian:
- Hanya `1` record yang tersimpan ke `dbStore`.
- `119` pemanggilan berikutnya dilewati oleh pengecekan duplikasi.
- Pada skenario dua gempa berbeda (masing-masing 60 siklus), tepat `2` record tersimpan.

Pada eksekusi `npm test` terhadap seluruh suite unit test backend saat ini (`app.controller.spec.ts`, `alerts.service.spec.ts`, `shelters.service.spec.ts`, `tsunami.service.spec.ts`, `users.service.spec.ts`), seluruh `5` suite dan `36` test case lulus menggunakan mock repository dan mock `fetch`.

---

## 4. Catatan Operasional

1. **Unique Constraint Database:** Kolom `bmkg_id` unik di PostgreSQL mencegah duplikasi jika dua proses menulis bersamaan.
2. **Distributed Locking (Rekomendasi Multi-Replika):** Jika backend dijalankan dengan lebih dari satu replika kontainer, setiap instance akan menjalankan `@Interval(30000)`. Gunakan distributed lock (misalnya Redis lock) apabila men-deploy secara horizontal.
3. **Catatan Endpoint BMKG:** Unit test saat ini mem-mock struktur respons `Infogempa.gempa` sebagai objek tunggal. Pastikan payload aktual dari endpoint BMKG yang dipanggil di `AlertsService` (`gempaterkini.json` vs `autogempa.json`) sesuai sebelum mengandalkan polling produksi.
