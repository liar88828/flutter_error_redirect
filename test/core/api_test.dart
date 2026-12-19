import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_error_redirect/core/api.dart';
import 'package:flutter_error_redirect/core/auth_session.dart';
import 'package:flutter_test/flutter_test.dart';

const _secureStorageChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  RequestOptions? lastOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastOptions = options;
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpClientAdapter originalAdapter;
  late Map<String, String> store;

  setUp(() {
    originalAdapter = dio.httpClientAdapter;
    store = <String, String>{};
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
  });

  tearDown(() async {
    dio.httpClientAdapter = originalAdapter;
    await AuthApiConfig.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _secureStorageChannel,
      null,
    );
  });

  group('AuthApiConfig', () {
    test('reads defaultBaseUrl and defaultHost from dotenv', () {
      dotenv.loadFromString(
        envString: '''
AUTH_API_BASE_URL=http://172.16.14.245:8000/api/
AUTH_API_HOST=short-url.test
''',
      );

      expect(AuthApiConfig.defaultBaseUrl, 'http://172.16.14.245:8000/api');
      expect(AuthApiConfig.defaultHost, 'short-url.test');
      expect(apiBaseUrl, AuthApiConfig.currentBaseUrl);
    });

    test('save, load, and reset persist overrides', () async {
      await AuthApiConfig.save(baseUrl: 'http://10.0.0.2:8000/api/', host: 'custom.test');
      expect(AuthApiConfig.currentBaseUrl, 'http://10.0.0.2:8000/api');
      expect(AuthApiConfig.currentHost, 'custom.test');

      await AuthApiConfig.load();
      expect(AuthApiConfig.currentBaseUrl, 'http://10.0.0.2:8000/api');
      expect(AuthApiConfig.currentHost, 'custom.test');

      await AuthApiConfig.save(baseUrl: 'http://10.0.0.3:8000/api', host: '');
      await AuthApiConfig.load();
      expect(AuthApiConfig.currentHost, isNull);

      await AuthApiConfig.reset();
      expect(AuthApiConfig.currentBaseUrl, AuthApiConfig.defaultBaseUrl);
    });
  });

  group('DeviceId & Dio interceptors', () {
    test('DeviceId generates and reuses persisted UUID', () async {
      final first = await DeviceId.get();
      final second = await DeviceId.get();

      expect(first, isNotEmpty);
      expect(second, first);
    });

    test('dio attaches Bearer token, Host, X-Device-Id, and clears session on 401', () async {
      store['api_access_token'] = 'bearer-123';
      store['api_user_email'] = 'a@b.com';
      store['api_user_password'] = 'secret';
      await AuthApiConfig.save(baseUrl: 'http://127.0.0.1:8000/api', host: 'short-url.test');

      final adapter = _FakeAdapter((options) {
        if (options.path == '/user') {
          return ResponseBody.fromString(
            jsonEncode({'message': 'Unauthenticated.'}),
            401,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({'ok': true}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });
      dio.httpClientAdapter = adapter;

      await dio.get<Map<String, dynamic>>('/ping');
      expect(adapter.lastOptions?.headers['Authorization'], 'Bearer bearer-123');
      expect(adapter.lastOptions?.headers['Host'], 'short-url.test');
      expect(adapter.lastOptions?.headers['X-Device-Id'], isNotEmpty);

      await expectLater(dio.get<Map<String, dynamic>>('/user'), throwsA(isA<DioException>()));
      expect(await AuthSession.getToken(), isNull);
    });
  });
}
