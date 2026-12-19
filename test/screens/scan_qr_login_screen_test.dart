import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_error_redirect/core/api.dart';
import 'package:flutter_error_redirect/screens/scan_qr_login_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _secureStorageChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
const _localAuthChannel = MethodChannel('plugins.flutter.io/local_auth');

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async => handler(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpClientAdapter originalAdapter;
  late Map<String, String> store;

  setUp(() {
    originalAdapter = dio.httpClientAdapter;
    store = <String, String>{
      'api_access_token': 'tok-1',
      'device_id': 'dev-1',
      'api_user_password': 'secret',
    };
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
      _localAuthChannel,
      (call) async {
        if (call.method == 'isDeviceSupported') return false;
        return false;
      },
    );
  });

  tearDown(() {
    dio.httpClientAdapter = originalAdapter;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _secureStorageChannel,
      null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _localAuthChannel,
      null,
    );
  });

  group('ScanQrLogin', () {
    testWidgets('renders manual QR approval fallback on desktop and opens manual token dialog', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await tester.pumpWidget(const MaterialApp(home: ScanQrLogin()));
      await tester.pumpAndSettle();

      expect(find.text('Scan QR Login'), findsOneWidget);
      expect(find.text('Manual QR Approval'), findsOneWidget);
      expect(find.text('Submit Token'), findsOneWidget);

      await tester.tap(find.byTooltip('Enter token manually'));
      await tester.pumpAndSettle();

      expect(find.text('Enter QR Token'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets('scans token, shows web info dialog, approves with saved password and pops', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      var approvedCalled = false;
      dio.httpClientAdapter = _FakeAdapter((options) {
        if (options.path == '/qr-login/scan') {
          return ResponseBody.fromString(
            jsonEncode({'browser': 'Chrome on Windows', 'ip': '172.16.14.1'}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        approvedCalled = true;
        return ResponseBody.fromString(
          jsonEncode({'approved': true}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      bool? popResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  popResult = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute<bool>(builder: (_) => const ScanQrLogin()),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'qr-token-123');
      await tester.tap(find.text('Submit Token'));
      await tester.pumpAndSettle();

      expect(find.text('Login to web?'), findsOneWidget);
      expect(find.text('Chrome on Windows\nIP: 172.16.14.1'), findsOneWidget);

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();

      expect(approvedCalled, isTrue);
      expect(popResult, isTrue);
    });

    testWidgets('prompts password with eye toggle if none saved and handles invalid QR', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      store.remove('api_user_password');
      var failScan = true;
      dio.httpClientAdapter = _FakeAdapter((options) {
        if (failScan) {
          return ResponseBody.fromString('{"message":"Expired"}', 422);
        }
        if (options.path == '/qr-login/scan') {
          return ResponseBody.fromString(
            jsonEncode({'browser': 'Firefox', 'ip': '10.0.0.2'}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({'approved': true}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      await tester.pumpWidget(const MaterialApp(home: ScanQrLogin()));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'bad-token');
      await tester.tap(find.text('Submit Token'));
      await tester.pumpAndSettle();

      expect(find.text('QR expired or invalid'), findsOneWidget);

      failScan = false;
      await tester.tap(find.text('Submit Token'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm password'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pump();
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'typed-pass');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    });
  });
}
