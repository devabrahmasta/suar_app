import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_map_tile_caching/flutter_map_tile_caching.dart';
import 'package:suar_app/core/services/notification_service.dart';
import 'package:suar_app/core/services/background_service.dart';
import 'package:suar_app/core/services/push_message_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'core/widgets/network_status_chip.dart';
import 'features/ews_ai/presentation/ews_provider.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError();
});

bool isFirebaseInitialized = false;

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint("Firebase: Menerima background message: ${message.messageId}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Allow startup without crashing if google-services.json is not configured
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    isFirebaseInitialized = true;
    debugPrint('Firebase: Inisialisasi SDK berhasil.');
  } catch (e) {
    debugPrint(
      'Firebase: Gagal inisialisasi (belum dikonfigurasi). Mode mock fallback aktif: $e',
    );
  }

  await NotificationService.init();
  if (isFirebaseInitialized) await PushMessageService.init();
  await BackgroundService.init();

  final prefs = await SharedPreferences.getInstance();

  await FMTCObjectBoxBackend().initialise();

  final store = FMTCStore('evacuation_map');
  await store.manage.create();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MainApp(),
    ),
  );
}

class MainApp extends ConsumerWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);

    // Register at root so notification taps work from any screen or cold start.
    ref.listen<AsyncValue<NotificationTap>>(notificationTapProvider, (
      previous,
      next,
    ) {
      final tap = next.value;
      if (tap != null) {
        _handleNotificationPayload(ref, router, tap.payload);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (NotificationService.initialPayload != null) {
        final payload = NotificationService.initialPayload!;
        NotificationService.initialPayload = null;
        _handleNotificationPayload(ref, router, payload);
      }
    });

    return MaterialApp.router(
      title: 'SUAR',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routeInformationProvider: router.routeInformationProvider,
      routeInformationParser: router.routeInformationParser,
      routerDelegate: router.routerDelegate,
      builder: (context, child) {
        return Stack(children: [?child, const NetworkStatusChip()]);
      },
    );
  }

  /// Handles tapped notification payloads above MaterialApp.router using [ref]
  /// and [router] directly, because this context has no GoRouter ancestor.
  Future<void> _handleNotificationPayload(
    WidgetRef ref,
    GoRouter router,
    String payload,
  ) async {
    if (payload == 'MOCK_ALERT') {
      // Simulation mode populates ewsProvider before minimizing the app.
    } else if (payload == 'REAL_EWS' || payload == 'EWS_ALERT') {
      await ref.read(ewsProvider.notifier).checkLatestThreat();
    } else {
      router.go('/');
      return;
    }

    // Redirect to Home if checkLatestThreat leaves ewsProvider empty.
    final alertData = ref.read(ewsProvider).value;
    if (alertData != null) {
      router.push('/alert');
    } else {
      router.go('/');
    }
  }
}
