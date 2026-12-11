import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import 'package:suar_app/core/utils/alert_text_utils.dart';
import 'package:suar_app/features/ews_ai/data/bmkg_service.dart';
import 'package:suar_app/core/services/notification_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:suar_app/core/utils/tsunami_potential.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
        ),
      );
      final bmkgService = BmkgService(dio);

      final latestGempa = await bmkgService.fetchLatestEarthquake();

      final lastGempaTime = prefs.getString('last_gempa_time_bg');
      final isFirstRun = lastGempaTime == null;

      if (lastGempaTime != latestGempa.dateTime) {
        await prefs.setString('last_gempa_time_bg', latestGempa.dateTime);

        // Ignore stale BMKG events so old earthquakes do not trigger alarms
        final gempaTime = DateTime.tryParse(latestGempa.dateTime);
        if (gempaTime != null) {
          final ageInMinutes = DateTime.now()
              .toUtc()
              .difference(gempaTime.toUtc())
              .inMinutes;
          // Skip events older than 30 min on first run, or older than 60 min afterwards
          if ((isFirstRun && ageInMinutes > 30) || ageInMinutes > 60) {
            debugPrint(
              "Background task: Gempa diabaikan karena kejadian sudah berlalu ($ageInMinutes menit lalu).",
            );
            return true;
          }
        }

        bool isDanger = false;
        final mag = double.tryParse(latestGempa.magnitude) ?? 0.0;
        final isTsunami = isTsunamiPotential(latestGempa.potensi);

        if (isTsunami || mag >= 7.0) {
          isDanger = true;
        } else if (mag >= 5.0) {
          try {
            final position = await Geolocator.getLastKnownPosition();
            if (position != null) {
              final coords = latestGempa.coordinates.split(',');
              if (coords.length >= 2) {
                final latGempa = double.tryParse(coords[0].trim()) ?? 0.0;
                final lngGempa = double.tryParse(coords[1].trim()) ?? 0.0;

                final distMeters = Geolocator.distanceBetween(
                  position.latitude,
                  position.longitude,
                  latGempa,
                  lngGempa,
                );
                final distKm = distMeters / 1000;

                if (mag >= 6.0 && distKm <= 1000) {
                  isDanger = true;
                } else if (mag >= 5.0 && distKm <= 500) {
                  isDanger = true;
                }
              } else {
                isDanger = true;
              }
            } else {
              isDanger = true;
            }
          } catch (e) {
            isDanger = true;
          }
        }

        if (isDanger) {
          await NotificationService.init();
          await NotificationService.showNotification(
            id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
            title: '⚠️ PERINGATAN BAHAYA (SUAR)',
            body:
                'Gempa M${latestGempa.magnitude} di ${latestGempa.wilayah}. ${latestGempa.potensi}',
            payload: 'EWS_ALERT',
          );
        }
      }
      return true;
    } catch (e) {
      debugPrint("Background task error: $e");
      return true;
    }
  });
}

class BackgroundService {
  static Future<void> init() async {
    await Workmanager().initialize(callbackDispatcher);

    await Workmanager().registerPeriodicTask(
      "suar_ews_background_check_1",
      "ewsBackgroundCheck",
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
    );
  }
}
