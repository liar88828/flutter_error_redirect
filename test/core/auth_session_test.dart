import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_error_redirect/core/api.dart';
import 'package:flutter_error_redirect/core/auth_session.dart';
import 'package:flutter_test/flutter_test.dart';

const _secureStorageChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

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

  setUp(() async {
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
    await AuthSession.instance.clearLocalSession();
  });

  tearDown(() async {
    await AuthSession.instance.clearLocalSession();
    dio.httpClientAdapter = originalAdapter;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _secureStorageChannel,
      null,
    );
  });

  group('AuthSession', () {
    test('login saves token, email, and password and emits user', () async {
      dio.httpClientAdapter = _FakeAdapter((options) {
        if (options.path == '/login') {
          return ResponseBody.fromString(
            jsonEncode({
              'access_token': 'tok-abc',
              'user': {'id': 1, 'name': 'Op', 'email': 'op@example.com'},
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString('{}', 200);
      });

      final emitted = <Map<String, dynamic>?>[];
      final sub = AuthSession.instance.stream.listen(emitted.add);
      addTearDown(sub.cancel);

      await AuthSession.instance.login(email: 'op@example.com', password: 'secret');

      expect(await AuthSession.getToken(), 'tok-abc');
      expect(await AuthSession.getEmail(), 'op@example.com');
      expect(await AuthSession.getPassword(), 'secret');
      expect(await AuthSession.hasCompleteSession(), isTrue);
      expect(AuthSession.instance.currentUser?['email'], 'op@example.com');
      expect(emitted.last?['email'], 'op@example.com');
    });

    test('login throws StateError when access_token is missing', () async {
      dio.httpClientAdapter = _FakeAdapter(
        (_) => ResponseBody.fromString(
          jsonEncode({'user': {}}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );

      await expectLater(
        AuthSession.instance.login(email: 'op@example.com', password: 'secret'),
        throwsStateError,
      );
    });

    test('logout clears local session even if server logout fails', () async {
      store['api_access_token'] = 'tok-abc';
      store['api_user_email'] = 'op@example.com';
      store['api_user_password'] = 'secret';

      dio.httpClientAdapter = _FakeAdapter((_) => ResponseBody.fromString('{"message":"err"}', 500));

      await AuthSession.instance.logout();

      expect(await AuthSession.hasCompleteSession(), isFalse);
      expect(AuthSession.instance.currentUser, isNull);
    });
  });
}
