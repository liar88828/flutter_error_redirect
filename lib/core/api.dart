import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import 'auth_session.dart';

class AuthApiConfig {
  AuthApiConfig._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _baseUrlKey = 'auth_api_base_url';
  static const String _hostKey = 'auth_api_host';

  static String? _overrideBaseUrl;
  static String? _overrideHost;
  static bool _hasOverrideHost = false;
  static final ValueNotifier<String> baseUrlNotifier = ValueNotifier<String>(defaultBaseUrl);

  static String get defaultBaseUrl {
    if (dotenv.isInitialized) {
      final configured = dotenv.env['AUTH_API_BASE_URL']?.trim() ?? '';
      if (configured.isNotEmpty) {
        return _normalizeUrl(configured);
      }
    }
    return 'http://short-url.test/api';
  }

  static String? get defaultHost {
    if (dotenv.isInitialized) {
      final host = dotenv.env['AUTH_API_HOST']?.trim() ?? '';
      if (host.isNotEmpty) {
        return host;
      }
    }
    return null;
  }

  static String get currentBaseUrl {
    final override = _overrideBaseUrl;
    if (override != null && override.isNotEmpty) {
      return override;
    }
    return defaultBaseUrl;
  }

  static String? get currentHost {
    if (_hasOverrideHost) {
      return _overrideHost;
    }
    return defaultHost;
  }

  static Future<void> load() async {
    final savedUrl = await _storage.read(key: _baseUrlKey);
    final savedHost = await _storage.read(key: _hostKey);

    _overrideBaseUrl = savedUrl != null && savedUrl.trim().isNotEmpty ? _normalizeUrl(savedUrl) : null;
    if (savedHost != null) {
      _hasOverrideHost = true;
      _overrideHost = savedHost.trim().isEmpty ? null : savedHost.trim();
    } else {
      _hasOverrideHost = false;
      _overrideHost = null;
    }

    dio.options.baseUrl = currentBaseUrl;
    baseUrlNotifier.value = currentBaseUrl;
  }

  static Future<void> save({required String baseUrl, String? host}) async {
    final normalizedUrl = _normalizeUrl(baseUrl);
    final trimmedHost = host?.trim() ?? '';

    await _storage.write(key: _baseUrlKey, value: normalizedUrl);
    await _storage.write(key: _hostKey, value: trimmedHost);

    _overrideBaseUrl = normalizedUrl;
    _hasOverrideHost = true;
    _overrideHost = trimmedHost.isEmpty ? null : trimmedHost;
    dio.options.baseUrl = currentBaseUrl;
    baseUrlNotifier.value = currentBaseUrl;
  }

  static Future<void> reset() async {
    await _storage.delete(key: _baseUrlKey);
    await _storage.delete(key: _hostKey);
    _overrideBaseUrl = null;
    _hasOverrideHost = false;
    _overrideHost = null;
    dio.options.baseUrl = defaultBaseUrl;
    baseUrlNotifier.value = currentBaseUrl;
  }

  static String _normalizeUrl(String url) => url.trim().replaceFirst(RegExp(r'/+$'), '');
}

String get apiBaseUrl => AuthApiConfig.currentBaseUrl;

final Dio dio = Dio(BaseOptions(baseUrl: AuthApiConfig.defaultBaseUrl, headers: const {'Accept': 'application/json'}))
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        options.baseUrl = AuthApiConfig.currentBaseUrl;
        final host = AuthApiConfig.currentHost;
        if (host != null && host.isNotEmpty) {
          options.headers['Host'] = host;
        } else {
          options.headers.remove('Host');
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
