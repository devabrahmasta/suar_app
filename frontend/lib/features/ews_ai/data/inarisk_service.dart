import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

class InaRiskService {
  final Dio _dio;

  InaRiskService(this._dio);

  Future<bool> checkTsunamiHazard(double latitude, double longitude) {
    return _queryHazardLayer(
      'https://gis.bnpb.go.id/server/rest/services/inarisk/tsunami_bahaya/MapServer/0/query',
      latitude,
      longitude,
      'InaRISK',
    );
  }

  Future<bool> checkLandslideHazard(double latitude, double longitude) {
    return _queryHazardLayer(
      'https://gis.bnpb.go.id/server/rest/services/inarisk/layer_bahaya_tanah_longsor/MapServer/0/query',
      latitude,
      longitude,
      'InaRISK Landslide',
    );
  }

  Future<bool> _queryHazardLayer(
    String url,
    double latitude,
    double longitude,
    String logPrefix,
  ) async {
    try {
      final response = await _dio.get(
        url,
        queryParameters: {
          'f': 'json',
          'geometryType': 'esriGeometryPoint',
          'geometry': '$longitude,$latitude',
          'inSR': '4326',
          'spatialRel': 'esriSpatialRelIntersects',
          'returnGeometry': 'false',
          'outFields': '*',
        },
      );

      if (response.statusCode == 200) {
        final features = response.data['features'];
        return features is List && features.isNotEmpty;
      }
      return false;
    } catch (e) {
      debugPrint('$logPrefix Error: $e');
      return false;
    }
  }
}
