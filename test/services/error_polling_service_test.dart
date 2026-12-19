import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_error_redirect/models/api_config.dart';
import 'package:flutter_error_redirect/repositories/api_config_repository_provider.dart';
import 'package:flutter_error_redirect/screens/error_detail_page.dart';
import 'package:flutter_error_redirect/services/error_polling_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _notifChannel = MethodChannel('dexterous.com/flutter/local_notifications');

class _RealHttpOverrides extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    SharedPreferences.setMockInitialValues({});
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _notifChannel,
      (call) async {
        calls.add(call);
        if (call.method == 'initialize') return true;
        if (call.method == 'getNotificationAppLaunchDetails') return null;
        return null;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _notifChannel,
      null,
    );
  });

  group('error_polling_service', () {
    test('shortClass returns the last namespace segment', () {
      expect(shortClass(r'Illuminate\Database\QueryException'), 'QueryException');
      expect(shortClass('PlainException'), 'PlainException');
    });

    test('apiHeaders includes the API key and JSON accept header', () {
      const config = ApiConfig(name: 'Prod', apiUrl: 'https://api.example.com', apiToken: 'token-123');

      final headers = apiHeaders(config);

      expect(headers['X-Api-Key'], 'token-123');
      expect(headers['Accept'], 'application/json');
    });

    testWidgets('openErrorDetail is safe when navigatorKey is unattached', (tester) async {
      openErrorDetail(5, configId: 1);
      await tester.pump();
    });

    testWidgets('openErrorDetail pushes ErrorDetailPage when navigatorKey is attached', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          home: const Scaffold(body: Text('Root')),
        ),
      );

      openErrorDetail(5, configId: 1);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(ErrorDetailPage, skipOffstage: false), findsOneWidget);
    });

    test('showTestNotif, showTapTestNotif, and showErrorNotification invoke notification channel', () async {
      await showTestNotif();
      await showTapTestNotif();
      await showErrorNotification(id: 7, title: 'Err', body: 'Msg', payload: '{"error_id":7}');

      final showCalls = calls.where((c) => c.method == 'show').toList();
      expect(showCalls.length, greaterThanOrEqualTo(3));
    });

    test('showRealNotif and pollErrors fetch from configured API and show notifications', () async {
      HttpOverrides.global = _RealHttpOverrides();
      addTearDown(() => HttpOverrides.global = null);

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((request) async {
        request.response.headers.contentType = ContentType.json;
        if (request.uri.path.endsWith('/notifications/count')) {
          request.response.write(
            jsonEncode({
              'count': 2,
              'latest': {'id': 11, 'class': r'App\Exceptions\Boom', 'app': 'Billing', 'message': 'Kaboom'},
            }),
          );
        } else if (request.uri.path.endsWith('/error-logs/latest-id')) {
          request.response.write(jsonEncode({'latest_id': 10}));
        } else if (request.uri.path.endsWith('/error-logs/new')) {
          request.response.write(
            jsonEncode({
              'data': [
                {'id': 12, 'app': 'Billing', 'class': 'Timeout', 'message': 'Timed out'},
              ],
            }),
          );
        } else {
          request.response.statusCode = 404;
        }
        await request.response.close();
      });

      final baseUrl = 'http://${server.address.address}:${server.port}/api';
      await apiConfigRepository.create(
        ApiConfig(name: 'TestAPI', apiUrl: baseUrl, apiToken: 'tok', isActive: true),
      );

      await showRealNotif();
      await pollErrors(); // primes last_id = 10
      await pollErrors(); // fetches new errors after_id = 10

      final showCalls = calls.where((c) => c.method == 'show').toList();
      expect(showCalls, isNotEmpty);
    });
  });
}
