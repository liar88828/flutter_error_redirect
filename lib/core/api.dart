import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import 'auth_session.dart';

String get apiBaseUrl {
  if (dotenv.isInitialized) {
    final configured = dotenv.env['AUTH_API_BASE_URL']?.trim() ?? '';
    if (configured.isNotEmpty) {
      return configured.replaceFirst(RegExp(r'/+$'), '');
    }
  }
  return 'http://short-url.test/api';
}

String? get _apiHostHeader {
  if (dotenv.isInitialized) {
    final host = dotenv.env['AUTH_API_HOST']?.trim() ?? '';
    if (host.isNotEmpty) {
      return host;
    }
  }
  return null;
}

final Dio dio = Dio(BaseOptions(baseUrl: apiBaseUrl, headers: const {'Accept': 'application/json'}))
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final host = _apiHostHeader;
        if (host != null) {
          options.headers['Host'] = host;
        }

        final token = await AuthSession.getToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }

        options.headers['X-Device-Id'] = await DeviceId.get();
        handler.next(options);
      },
      onError: (error, handler) async {
        final isLoginRequest = error.requestOptions.path.endsWith('/login');
        if (error.response?.statusCode == 401 && !isLoginRequest) {
          await AuthSession.instance.clearLocalSession();
        }
        handler.next(error);
      },
    ),
  );

class DeviceId {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _key = 'device_id';

  static Future<String> get() async {
    var id = await _storage.read(key: _key);
    if (id == null) {
      id = const Uuid().v4();
      await _storage.write(key: _key, value: id);
    }
    return id;
  }
}
