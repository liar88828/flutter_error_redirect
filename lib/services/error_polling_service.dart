import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../constants/api_routes.dart';
import '../models/api_config.dart';
import '../models/notification_summary.dart';
import '../repositories/api_config_repository_provider.dart';
import '../screens/error_detail_page.dart'; // adjust to the real path
import 'login_challenge_service.dart';

final notif = FlutterLocalNotificationsPlugin();

bool get _isMobile => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

const _details = NotificationDetails(
  android: AndroidNotificationDetails(
    'errors',
    'Errors',
    channelDescription: 'Notifications for error log alerts',
    importance: Importance.high,
    priority: Priority.high,
  ),
  iOS: DarwinNotificationDetails(),
  macOS: DarwinNotificationDetails(),
  linux: LinuxNotificationDetails(),
  windows: WindowsNotificationDetails(),
);

String shortClass(dynamic value) => value.toString().split('\\').last;

Map<String, String> apiHeaders(ApiConfig config) => {'X-Api-Key': config.apiToken, 'Accept': 'application/json'};
bool _notifReady = false;

Future<void> initNotif() async {
  if (_notifReady) {
    debugPrint('[Notif] initNotif skipped, already initialized');
    return;
  }
  debugPrint('[Notif] initNotif start, platform = $defaultTargetPlatform');

  final ok = await notif.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
      macOS: DarwinInitializationSettings(),
      linux: LinuxInitializationSettings(defaultActionName: 'Open'),
      windows: WindowsInitializationSettings(
        appName: 'Error Redirect',
        appUserModelId: 'com.unwahas.errorredirect',
        guid: '8f0c2d3e-5b7a-4c1d-9e62-3a4b5c6d7e8f',
      ),
    ),
    onDidReceiveNotificationResponse: _onNotifTap,
  );
  debugPrint('[Notif] initialize returned: $ok, click callback registered');

  await notif
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(
        const AndroidNotificationChannel(
          'errors',
          'Errors',
          description: 'Notifications for error log alerts',
          importance: Importance.high,
        ),
      );

  // Was the app started by clicking a toast?
  final launch = await notif.getNotificationAppLaunchDetails();
  debugPrint(
    '[Notif] launched by notification: ${launch?.didNotificationLaunchApp ?? false}, '
    'payload = ${launch?.notificationResponse?.payload}',
  );
  final launchResponse = launch?.notificationResponse;
  if ((launch?.didNotificationLaunchApp ?? false) && launchResponse != null) {
    debugPrint('[Notif] handling launch click');
    _onNotifTap(launchResponse);
  }

  _notifReady = true;
}

Future<void> showTestNotif() async {
  await initNotif();

  try {
    await notif.show(
      id: 999,
      title: 'Test Notification',
      body: 'If you see this, notifications are working!',
      notificationDetails: _details,
    );
    debugPrint('[Notif] show() completed without error');
  } catch (e, st) {
    debugPrint('[Notif] show() failed: $e\n$st');
    rethrow;
  }
}

Future<void> showRealNotif() async {
  final storedConfigs = await apiConfigRepository.getAll();
  final configs = storedConfigs.isEmpty
      ? [await apiConfigRepository.load()]
      : storedConfigs.where((config) => config.isActive).toList();
  if (configs.isEmpty) return;

  await initNotif();

  for (final config in configs) {
    try {
      final response = await http.get(ApiRoutes.notificationCountUri(config.apiUrl), headers: apiHeaders(config));

      if (response.statusCode != 200) {
        debugPrint('[Notif] ${config.name}: HTTP ${response.statusCode}');
        continue;
      }

      final body = jsonDecode(response.body) as Map<String, dynamic>;

      // 1. Parse the response into your DTO
      final summary = NotificationSummary.fromJson(body);

      // 2. Access strongly-typed properties instead of map keys
      if (summary.count <= 0 || summary.latest == null) {
        debugPrint('[Notif] ${config.name}: no unresolved errors, no notification');
        continue;
      }

      // Safe to use '!' because we just checked for null above
      final latest = summary.latest!;

      await notif.show(
        id: config.id == null ? 2000000 : 2000000 + config.id!,
        title: '${config.name} • ${shortClass(latest.className)} (${summary.count} unresolved)',
        body: latest.message,
        notificationDetails: _details,
        payload: jsonEncode({'config_id': config.id, 'error_id': latest.id}),
      );

      debugPrint('[Notif] ${config.name}: shown, count = ${summary.count}, first error #${latest.id}');
    } catch (e, st) {
      debugPrint('[Notif] ${config.name}: failed: $e\n$st');
    }
  }
}

Future<void> pollErrors() async {
  final storedConfigs = await apiConfigRepository.getAll();
  final activeConfigs = storedConfigs.where((config) => config.isActive).toList();
  final configsToPoll = storedConfigs.isEmpty ? [await apiConfigRepository.load()] : activeConfigs;
  if (configsToPoll.isEmpty) return;

  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  Object? firstError;
  for (final config in configsToPoll) {
    try {
      await _pollConfig(config, prefs);
    } catch (error) {
      firstError ??= error;
    }
  }
  if (firstError != null) throw firstError;
}

Future<void> _pollConfig(ApiConfig config, SharedPreferences prefs) async {
  final lastIdKey = config.id == null ? 'last_id' : 'last_id_${config.id}';
  var last = prefs.getInt(lastIdKey);
  if (last == null && config.id == 1) {
    last = prefs.getInt('last_id');
    if (last != null) await prefs.setInt(lastIdKey, last);
  }

  if (last == null) {
    final response = await http.get(ApiRoutes.latestErrorLogIdUri(config.apiUrl), headers: apiHeaders(config));
    if (response.statusCode == 200) {
      final latestId = (jsonDecode(response.body) as Map<String, dynamic>)['id'];
      if (latestId is int) await prefs.setInt(lastIdKey, latestId);
      debugPrint('[Poll] ${config.name}: baseline set to $latestId (no notification)');
    } else {
      debugPrint('[Poll] ${config.name}: baseline failed, HTTP ${response.statusCode}');
    }
    return;
  }

  final response = await http.get(ApiRoutes.newErrorLogsUri(config.apiUrl, afterId: last), headers: apiHeaders(config));
  if (response.statusCode != 200) {
    debugPrint('[Poll] ${config.name}: HTTP ${response.statusCode}');
    throw Exception('HTTP ${response.statusCode}');
  }

  final errors = jsonDecode(response.body) as List<dynamic>;
  debugPrint('[Poll] ${config.name}: ${errors.length} new error(s) after id $last');

  await initNotif();

  for (final error in errors) {
    final item = error as Map<String, dynamic>;
    final errorId = item['id'] as int;
    final notificationId = config.id == null ? errorId : ((config.id! * 1000003 + errorId) & 0x7fffffff);

    await notif.show(
      id: notificationId,
      title: '${config.name} • ${item['app'] ?? ''}: ${shortClass(item['class'])}',
      body: item['message']?.toString() ?? '',
      notificationDetails: _details,
    );
    debugPrint('[Poll] ${config.name}: notification shown for error id $errorId');
  }
  if (errors.isNotEmpty) {
    final lastId = (errors.last as Map<String, dynamic>)['id'];
    if (lastId is int) await prefs.setInt(lastIdKey, lastId);
    debugPrint('[Poll] ${config.name}: last id saved = $lastId');
  }
}

Timer? _desktopTimer;

/// Mobile: WorkManager periodic task. Desktop: in-app Timer (only runs while the app is open).
Future<void> startPolling() async {
  if (_isMobile) {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask('poll-errors', 'pollErrors', frequency: const Duration(minutes: 15));
  } else {
    _desktopTimer?.cancel();
    _desktopTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      pollErrors().catchError((Object e) => debugPrint('Desktop polling error: $e'));
    });
  }
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      WidgetsFlutterBinding.ensureInitialized(); // Required in background isolate
      await pollErrors();
      return true;
    } catch (e, stack) {
      debugPrint('Background polling error: $e\n$stack');
      return false;
    }
  });
}

final navigatorKey = GlobalKey<NavigatorState>();

void _onNotifTap(NotificationResponse response) {
  debugPrint(
    '[Notif] >>> CLICK received | type=${response.notificationResponseType} '
    'id=${response.id} actionId=${response.actionId} payload=${response.payload}',
  );

  final payload = response.payload;
  if (payload == null || payload.isEmpty) {
    debugPrint('[Notif] STOP: payload is null/empty (toast has no payload, e.g. a per-error toast from _pollConfig)');
    return;
  }

  try {
    final data = jsonDecode(payload) as Map<String, dynamic>;
    if (data['type'] == 'login_challenge') {
      LoginChallengeService.instance.openChallengeFromPayload(data);
      return;
    }
    final errorId = (data['error_id'] as num?)?.toInt();
    final configId = (data['config_id'] as num?)?.toInt();
    debugPrint('[Notif] parsed payload: error_id=$errorId config_id=$configId');
    if (errorId == null) {
      debugPrint('[Notif] STOP: error_id missing in payload');
      return;
    }

    openErrorDetail(errorId, configId: configId);
  } catch (e, st) {
    debugPrint('[Notif] STOP: open detail failed: $e\n$st');
  }
}

void openErrorDetail(int errorId, {int? configId}) {
  // Run after the current frame so the navigator is ready.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final nav = navigatorKey.currentState;
    if (nav == null) {
      debugPrint('[Notif] STOP: navigatorKey.currentState is null (key not attached to MaterialApp)');
      return;
    }
    debugPrint('[Notif] pushing ErrorDetailPage(id: $errorId, configId: $configId)');
    nav
        .push(
          MaterialPageRoute<void>(
            builder: (_) {
              debugPrint('[Notif] ErrorDetailPage builder called');
              return ErrorDetailPage(id: errorId, configId: configId);
            },
          ),
        )
        .then((_) => debugPrint('[Notif] ErrorDetailPage closed'));
  });
  WidgetsBinding.instance.scheduleFrame(); // force a frame if the window is in the background
  debugPrint('[Notif] post-frame callback scheduled');
}

Future<void> showTapTestNotif() async {
  await initNotif();
  await notif.show(
    id: 998,
    title: 'Tap test',
    body: 'Click me',
    notificationDetails: _details,
    payload: jsonEncode({'config_id': 1, 'error_id': 5}),
  );
}

Future<void> showErrorNotification({
  required int id,
  required String title,
  required String body,
  String? payload,
}) async {
  await initNotif();
  await notif.show(id: id, title: title, body: body, notificationDetails: _details, payload: payload);
}
