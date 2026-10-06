import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';

import 'screens/home_menu_page.dart';
import 'services/error_polling_service.dart';

bool get _isDesktopPlatform =>
    defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.linux;

bool _polling = false;
Future<void> _safePoll() async {
  if (_polling) {
    debugPrint('[Poll] Skipped, previous poll still running');
    return;
  }
  _polling = true;
  final sw = Stopwatch()..start();
  debugPrint('[Poll] Start ${DateTime.now().toIso8601String()}');
  try {
    // TEMP: force a toast on every poll to verify notifications work
    await showRealNotif();

    await pollErrors();
    debugPrint('[Poll] Done in ${sw.elapsedMilliseconds} ms');
  } catch (e) {
    debugPrint('[Poll] Error: $e');
  } finally {
    _polling = false;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize notifications for platforms.
  // Note: flutter_local_notifications has very limited/different setup for Web.
  // Make sure your initNotif() handles web gracefully (or ignores it).
  await initNotif();

  // ALWAYS check kIsWeb first before checking defaultTargetPlatform
  if (kIsWeb) {
    // --- WEB PERIODIC TIMER (1 minute while tab is open) ---
    debugPrint('[Poll] Web timer started (every 1 min)');
    _safePoll();
    Timer.periodic(const Duration(minutes: 1), (timer) {
      debugPrint('[Poll] Timer tick #${timer.tick}');
      _safePoll();
    });
  } else if (defaultTargetPlatform == TargetPlatform.android) {
    // --- ANDROID BACKGROUND WORKER (OS minimum is 15 min) ---
    await notif
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    await Workmanager().initialize(callbackDispatcher, isInDebugMode: kDebugMode);

    await Workmanager().registerPeriodicTask(
      'err-poll',
      'err-poll',
      frequency: const Duration(minutes: 1),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      constraints: Constraints(networkType: NetworkType.connected),
    );
    debugPrint('[Poll] Android WorkManager registered (every 15 min)');
  } else if (_isDesktopPlatform || defaultTargetPlatform == TargetPlatform.iOS) {
    // --- DESKTOP / iOS PERIODIC TIMER (1 minute) ---
    debugPrint('[Poll] Foreground timer started (every 1 min)');
    _safePoll();
    Timer.periodic(const Duration(minutes: 1), (timer) {
      debugPrint('[Poll] Timer tick #${timer.tick}');
      _safePoll();
    });
  }

  runApp(
    MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Error Logs',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.red),
      home: const HomeMenuPage(),
    ),
  );
}
