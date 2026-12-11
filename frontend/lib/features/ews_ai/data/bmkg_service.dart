import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:suar_app/core/config/app_config.dart';
import '../domain/gempa_model.dart';

class BmkgService {
  final Dio _dio;

  BmkgService(this._dio);

  Future<GempaModel> fetchLatestEarthquake() async {
    debugPrint('BmkgService: Memulai pengambilan data gempa bumi terbaru...');
    try {
      const String baseUrl = AppConfig.backendUrl;
      debugPrint(
        'BmkgService: Mencoba mengambil dari NestJS cloud backend: $baseUrl/alerts/latest',
      );
      final response = await _dio.get('$baseUrl/alerts/latest');
      if (response.statusCode == 200 && response.data != null) {
        debugPrint('BmkgService: Kueri ke NestJS cloud backend berhasil.');
        final gempa = GempaModel.fromBackendJson(response.data);
        debugPrint(
          'BmkgService: Data gempa cloud ter-parse -> Wilayah: ${gempa.wilayah}, Mag: ${gempa.magnitude}',
        );
        return gempa;
      }
      debugPrint(
        'BmkgService: Cloud backend merespons tapi data null atau status bukan 200.',
      );
    } catch (e) {
      debugPrint(
        'BmkgService: Kueri ke NestJS cloud backend gagal ($e). Beralih ke fallback langsung BMKG...',
      );
    }

    try {
      const url = 'https://data.bmkg.go.id/DataMKG/TEWS/autogempa.json';
      debugPrint('BmkgService: Melakukan koneksi langsung ke API BMKG: $url');
      final response = await _dio.get(url);

      if (response.statusCode == 200) {
        debugPrint('BmkgService: Koneksi langsung ke BMKG sukses.');
        final gempa = GempaModel.fromJson(response.data);
        debugPrint(
          'BmkgService: Data gempa BMKG ter-parse -> Wilayah: ${gempa.wilayah}, Mag: ${gempa.magnitude}',
        );
        return gempa;
      } else {
        throw Exception(
          'Gagal menghubungi server BMKG: ${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint(
        'BmkgService Error ($e). Menggunakan data gempa fallback luring...',
      );
      return GempaModel(
        tanggal: '17 Mar 2026',
        jam: '12:00:00 WIB',
        dateTime: DateTime.now().toIso8601String(),
        coordinates: '-7.80, 110.36',
        magnitude: '4.1',
        kedalaman: '10 km',
        wilayah: 'Wilayah Pesisir Indonesia (Mode Luring)',
        potensi: 'Tidak berpotensi tsunami',
        dirasakan: 'II-III MMI',
        shakemapUrl: '',
      );
    }
  }
}
