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

  // Initialize notifications for all desktop and mobile platforms
  await initNotif();

  if (defaultTargetPlatform == TargetPlatform.android) {
    // --- ANDROID BACKGROUND WORKER (OS minimum is 15 min) ---
    await notif
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    await Workmanager().initialize(callbackDispatcher, isInDebugMode: kDebugMode);

    await Workmanager().registerPeriodicTask(
      'err-poll',
      'err-poll',
      frequency: const Duration(minutes: 15),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      constraints: Constraints(networkType: NetworkType.connected),
    );
    debugPrint('[Poll] Android WorkManager registered (every 15 min)');
  } else if (_isDesktopPlatform) {
    // --- DESKTOP PERIODIC TIMER (1 minute) ---
    debugPrint('[Poll] Desktop timer started (every 1 min)');
    _safePoll(); // run once on startup for quick testing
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
