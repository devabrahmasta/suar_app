import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../main.dart';
import '../domain/user_model.dart';
import '../data/user_local_service.dart';
import '../../../core/services/suar_backend_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class UserNotifier extends Notifier<UserModel?> {
  bool _hasSyncedOnStartup = false;

  Future<String> _getRealOrMockFcmToken(String deviceId) async {
    if (isFirebaseInitialized) {
      try {
        final messaging = FirebaseMessaging.instance;
        await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        final token = await messaging.getToken();
        if (token != null) {
          debugPrint(
            'UserNotifier: Berhasil mendapatkan token FCM asli: $token',
          );
          return token;
        }
      } catch (e) {
        debugPrint(
          'UserNotifier: Gagal mendapatkan token asli ($e). Fallback ke mock.',
        );
      }
    }
    final prefix = deviceId.length >= 8 ? deviceId.substring(0, 8) : deviceId;
    final fallbackToken = 'mock_token_$prefix';
    debugPrint('UserNotifier: Menggunakan fallback token FCM: $fallbackToken');
    return fallbackToken;
  }

  void _listenTokenRefresh() {
    if (!isFirebaseInitialized) return;

    final subscription = FirebaseMessaging.instance.onTokenRefresh.listen(
      _registerRefreshedToken,
    );
    ref.onDispose(subscription.cancel);
  }

  Future<void> _registerRefreshedToken(String token) async {
    final user = state;
    if (user == null) return;

    try {
      await ref
          .read(suarBackendServiceProvider)
          .registerDevice(
            deviceId: user.deviceId,
            fcmToken: token,
            homeType: user.homeType,
            homeLatitude: user.homeLatitude,
            homeLongitude: user.homeLongitude,
          );
    } catch (e) {
      debugPrint('UserNotifier: Gagal memperbarui token FCM ke backend: $e');
    }
  }

  @override
  UserModel? build() {
    _listenTokenRefresh();
    final prefs = ref.watch(sharedPreferencesProvider);
    final String? userJson = prefs.getString('user_cache');

    if (userJson != null) {
      final user = UserModel.fromMap(jsonDecode(userJson));
      debugPrint(
        'UserNotifier: Profil pengguna ditemukan di cache: ${user.fullName} (${user.deviceId})',
      );

      if (!_hasSyncedOnStartup) {
        _hasSyncedOnStartup = true;
        debugPrint(
          'UserNotifier: Memulai sinkronisasi latar belakang ke cloud backend...',
        );
        Future.microtask(() => _syncDeviceInBackground(user));
      }

      return user;
    }
    debugPrint('UserNotifier: Tidak ada profil pengguna ter-cache.');
    return null;
  }

  Future<void> _syncDeviceInBackground(UserModel user) async {
    try {
      final fcmToken = await _getRealOrMockFcmToken(user.deviceId);
      final backendService = ref.read(suarBackendServiceProvider);
      await backendService.registerDevice(
        deviceId: user.deviceId,
        fcmToken: fcmToken,
        homeType: user.homeType,
        homeLatitude: user.homeLatitude,
        homeLongitude: user.homeLongitude,
      );
      debugPrint(
        'UserNotifier: Sinkronisasi latar belakang ke backend berhasil.',
      );
    } catch (e) {
      debugPrint(
        'UserNotifier: Sinkronisasi latar belakang gagal (offline mode tetap berjalan): $e',
      );
    }
  }

  Future<void> createUser({
    required String name,
    required String homeType,
    String specialNeeds = 'Tidak Ada',
    required double? homeLat,
    required double? homeLng,
  }) async {
    debugPrint(
      'UserNotifier: Membuat profil pengguna baru: $name ($specialNeeds)',
    );
    final String generatedDeviceId = const Uuid().v4();
    final user = UserModel(
      fullName: name,
      deviceId: generatedDeviceId,
      homeType: homeType,
      specialNeeds: specialNeeds,
      homeLatitude: homeLat,
      homeLongitude: homeLng,
    );

    await UserLocalService.saveUser(user);
    state = user;

    debugPrint(
      'UserNotifier: Mendaftarkan perangkat baru $generatedDeviceId ke cloud backend...',
    );
    try {
      final fcmToken = await _getRealOrMockFcmToken(generatedDeviceId);
      final backendService = ref.read(suarBackendServiceProvider);
      await backendService.registerDevice(
        deviceId: generatedDeviceId,
        fcmToken: fcmToken,
        homeType: homeType,
        homeLatitude: homeLat,
        homeLongitude: homeLng,
      );
      debugPrint('UserNotifier: Pendaftaran perangkat baru ke backend sukses.');
    } catch (e) {
      debugPrint(
        'UserNotifier: Pendaftaran perangkat baru ke backend gagal (offline mode tetap berjalan): $e',
      );
    }
  }
}

final userProvider = NotifierProvider<UserNotifier, UserModel?>(() {
  return UserNotifier();
});
