import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../constants/api_routes.dart';
import '../models/api_config.dart';
import '../repositories/api_config_repository_provider.dart';

final notif = FlutterLocalNotificationsPlugin();

String shortClass(dynamic value) => value.toString().split('\\').last;

Map<String, String> apiHeaders(ApiConfig config) => {'X-Api-Key': config.apiToken, 'Accept': 'application/json'};

Future<void> initNotif() =>
    notif.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));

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
    }
    return;
  }

  final response = await http.get(ApiRoutes.newErrorLogsUri(config.apiUrl, afterId: last), headers: apiHeaders(config));
  if (response.statusCode != 200) {
    throw Exception('HTTP ${response.statusCode}');
  }

  final errors = jsonDecode(response.body) as List<dynamic>;
  await initNotif();
  for (final error in errors) {
    final item = error as Map<String, dynamic>;
    final errorId = item['id'] as int;
    final notificationId = config.id == null ? errorId : ((config.id! * 1000003 + errorId) & 0x7fffffff);
    await notif.show(
      notificationId,
      '${config.name} • ${item['app'] ?? ''}: ${shortClass(item['class'])}',
      item['message']?.toString() ?? '',
      const NotificationDetails(
        android: AndroidNotificationDetails('errors', 'Errors', importance: Importance.high, priority: Priority.high),
      ),
    );
  }
  if (errors.isNotEmpty) {
    final lastId = (errors.last as Map<String, dynamic>)['id'];
    if (lastId is int) await prefs.setInt(lastIdKey, lastId);
  }
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await pollErrors();
      return true;
    } catch (_) {
      return false;
    }
  });
}
