import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../services/login_challenge_service.dart';
import 'api.dart';

class AuthSession {
  AuthSession._();

  static final AuthSession instance = AuthSession._();
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _tokenKey = 'api_access_token';

  final StreamController<Map<String, dynamic>?> _controller = StreamController<Map<String, dynamic>?>.broadcast();
  Map<String, dynamic>? _currentUser;
  bool _restored = false;

  Stream<Map<String, dynamic>?> get stream => _controller.stream;
  Map<String, dynamic>? get currentUser => _currentUser;

  static Future<String?> getToken() => _storage.read(key: _tokenKey);

  Future<Map<String, dynamic>?> restore() async {
    if (_restored) {
      return _currentUser;
    }

    await AuthApiConfig.load();

    final token = await getToken();
    if (token == null || token.isEmpty) {
      _currentUser = null;
      _restored = true;
      return null;
    }

    try {
      final response = await dio.get<Map<String, dynamic>>('/user');
      _currentUser = response.data;
      if (_currentUser != null) {
        LoginChallengeService.instance.start();
      }
    } catch (_) {
      await _storage.delete(key: _tokenKey);
      _currentUser = null;
    }

    _restored = true;
    return _currentUser;
  }

  Future<void> login({required String email, required String password}) async {
    final deviceId = await DeviceId.get();
    final response = await dio.post<Map<String, dynamic>>(
      '/login',
      data: {'email': email, 'password': password, 'device_name': deviceId},
    );

    final data = response.data ?? const <String, dynamic>{};
    final token = data['access_token']?.toString() ?? '';
    if (token.isEmpty) {
      throw StateError('Missing access_token in login response.');
    }

    await _storage.write(key: _tokenKey, value: token);
    final user = data['user'];
    _currentUser = user is Map<String, dynamic> ? user : <String, dynamic>{'email': email};
    _restored = true;
    _controller.add(_currentUser);
    LoginChallengeService.instance.start();
  }

  Future<void> logout() async {
    try {
      final token = await getToken();
      if (token != null && token.isNotEmpty) {
        await dio.post<void>('/logout');
      }
    } catch (_) {
      // Clear local session even if the server token is already invalid.
    } finally {
      await clearLocalSession();
    }
  }

  Future<void> clearLocalSession() async {
    LoginChallengeService.instance.stop();
    await _storage.delete(key: _tokenKey);
    _currentUser = null;
    _restored = true;
    _controller.add(null);
  }
}
