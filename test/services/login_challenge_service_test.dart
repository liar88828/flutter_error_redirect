import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_error_redirect/core/api.dart';
import 'package:flutter_error_redirect/core/auth_session.dart';
import 'package:flutter_error_redirect/services/error_polling_service.dart';
import 'package:flutter_error_redirect/services/firebase_messaging_service.dart';
import 'package:flutter_error_redirect/services/login_challenge_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _secureStorageChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
const _notifChannel = MethodChannel('dexterous.com/flutter/local_notifications');

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  RequestOptions? lastOptions;
  dynamic lastData;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastOptions = options;
    lastData = options.data;
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpClientAdapter originalAdapter;

  setUp(() {
    originalAdapter = dio.httpClientAdapter;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final store = <String, String>{'api_access_token': 'test-token', 'device_id': 'test-device'};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _secureStorageChannel,
      (call) async {
        final args = (call.arguments as Map?) ?? const {};
        switch (call.method) {
          case 'write':
            store[args['key'] as String] = args['value'] as String;
            return null;
          case 'read':
            return store[args['key'] as String];
          case 'delete':
            store.remove(args['key'] as String);
            return null;
          default:
            return null;
        }
      },
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _notifChannel,
      (call) async {
        if (call.method == 'initialize') return true;
        return null;
      },
    );
  });

  tearDown(() async {
    dio.httpClientAdapter = originalAdapter;
    LoginChallengeService.instance.stop();
    fcmTokenNotifier.value = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _secureStorageChannel,
      null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _notifChannel,
      null,
    );
  });

  group('LoginChallengeService', () {
    test('is a singleton and start/stop are safe when unauthenticated', () {
      expect(LoginChallengeService.instance, same(LoginChallengeService.instance));
      LoginChallengeService.instance.start();
      LoginChallengeService.instance.stop();
    });

    testWidgets('openChallengeDialog does nothing when no navigator is attached', (tester) async {
      await LoginChallengeService.instance.openChallengeDialog({
        'token': 'abc',
        'options': [11, 22, 33, 44, 55, 66],
      });

      expect(find.text('Approve sign-in?'), findsNothing);
    });

    testWidgets('openChallengeDialog ignores challenges without options', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      await LoginChallengeService.instance.openChallengeDialog({'token': 'abc', 'options': <int>[]});
      await tester.pumpAndSettle();

      expect(find.text('Approve sign-in?'), findsNothing);
    });

    testWidgets('tapping a number sends respond request and shows approved snackbar', (tester) async {
      final adapter = _FakeAdapter(
        (_) => ResponseBody.fromString(
          jsonEncode({'approved': true, 'status': 'approved'}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );
      dio.httpClientAdapter = adapter;

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      final future = LoginChallengeService.instance.openChallengeFromPayload({
        'type': 'login_challenge',
        'token': 'tok-1',
        'options': [12, 23, 34, 45, 56, 76],
        'browser': 'Chrome on Windows',
        'ip': '10.0.0.5',
      });
      await tester.pumpAndSettle();

      expect(find.text('Approve sign-in?'), findsOneWidget);
      await tester.tap(find.text('12'));
      await tester.pumpAndSettle();
      await future;

      expect(adapter.lastOptions?.path, '/login-challenge/respond');
      expect(adapter.lastData, {'token': 'tok-1', 'number': 12});
      expect(find.text('Web login approved'), findsOneWidget);
    });

    testWidgets('tapping Deny sends deny=true and shows denied snackbar', (tester) async {
      final adapter = _FakeAdapter(
        (_) => ResponseBody.fromString(
          jsonEncode({'approved': false, 'status': 'rejected'}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );
      dio.httpClientAdapter = adapter;

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      final future = LoginChallengeService.instance.openChallengeDialog({
        'token': 'tok-2',
        'options': [12, 23, 34, 45, 56, 76],
        'browser': 'Firefox on Linux',
        'ip': '10.0.0.9',
      });
      await tester.pumpAndSettle();

      await tester.tap(find.text('Deny'));
      await tester.pumpAndSettle();
      await future;

      expect(adapter.lastData, {'token': 'tok-2', 'deny': true});
      expect(find.text('Sign-in denied'), findsOneWidget);
    });

    testWidgets('network error on respond closes dialog with Sign-in denied', (tester) async {
      dio.httpClientAdapter = _FakeAdapter(
        (_) => ResponseBody.fromString('{"message":"Expired"}', 422),
      );

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      final future = LoginChallengeService.instance.openChallengeDialog({
        'token': 'tok-3',
        'options': [12, 23, 34, 45, 56, 76],
      });
      await tester.pumpAndSettle();

      await tester.tap(find.text('23'));
      await tester.pumpAndSettle();
      await future;

      expect(find.text('Sign-in denied'), findsOneWidget);
    });

    test('start syncs FCM token and polls pending challenge cleanly', () async {
      fcmTokenNotifier.value = 'fcm-test-token';
      var fcmSynced = false;
      var pendingPolled = false;

      dio.httpClientAdapter = _FakeAdapter((options) {
        if (options.path == '/login') {
          return ResponseBody.fromString(
            jsonEncode({
              'access_token': 'tok',
              'user': {'id': 1, 'email': 'a@b.com'},
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        if (options.path == '/device/fcm-token') {
          fcmSynced = true;
          return ResponseBody.fromString(
            jsonEncode({'saved': true}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        if (options.path == '/login-challenge/pending') {
          pendingPolled = true;
          return ResponseBody.fromString(
            jsonEncode({'challenge': null}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString('{}', 200);
      });

      await AuthSession.instance.login(email: 'a@b.com', password: 'secret');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      LoginChallengeService.instance.stop();

      expect(fcmSynced, isTrue);
      expect(pendingPolled, isTrue);

      await AuthSession.instance.clearLocalSession();
    });
  });
}
