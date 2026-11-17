import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions? get currentPlatform {
    if (kIsWeb) {
      return web;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final options = android;
      if (options.apiKey.isNotEmpty &&
          options.appId.isNotEmpty &&
          options.messagingSenderId.isNotEmpty &&
          options.projectId.isNotEmpty) {
        return options;
      }
    }

    // Other native platforms (iOS, macOS) or Android without .env fallback
    // use their platform config files (google-services.json / GoogleService-Info.plist).
    return null;
  }

  static FirebaseOptions get web => FirebaseOptions(
    apiKey: _env('FIREBASE_WEB_API_KEY', const String.fromEnvironment('FIREBASE_WEB_API_KEY')),
    appId: _env('FIREBASE_WEB_APP_ID', const String.fromEnvironment('FIREBASE_WEB_APP_ID')),
    messagingSenderId: _env(
      'FIREBASE_WEB_MESSAGING_SENDER_ID',
      const String.fromEnvironment('FIREBASE_WEB_MESSAGING_SENDER_ID'),
    ),
    projectId: _env('FIREBASE_WEB_PROJECT_ID', const String.fromEnvironment('FIREBASE_WEB_PROJECT_ID')),
    authDomain: _env('FIREBASE_WEB_AUTH_DOMAIN', const String.fromEnvironment('FIREBASE_WEB_AUTH_DOMAIN')),
    storageBucket: _env('FIREBASE_WEB_STORAGE_BUCKET', const String.fromEnvironment('FIREBASE_WEB_STORAGE_BUCKET')),
    measurementId: _env('FIREBASE_WEB_MEASUREMENT_ID', const String.fromEnvironment('FIREBASE_WEB_MEASUREMENT_ID')),
  );

  static FirebaseOptions get android => FirebaseOptions(
    apiKey: _envWithFallback(
      'FIREBASE_ANDROID_API_KEY',
      const String.fromEnvironment('FIREBASE_ANDROID_API_KEY'),
      web.apiKey,
    ),
    appId: _envWithFallback(
      'FIREBASE_ANDROID_APP_ID',
      const String.fromEnvironment('FIREBASE_ANDROID_APP_ID'),
      web.appId,
    ),
    messagingSenderId: _envWithFallback(
      'FIREBASE_ANDROID_MESSAGING_SENDER_ID',
      const String.fromEnvironment('FIREBASE_ANDROID_MESSAGING_SENDER_ID'),
      web.messagingSenderId,
    ),
    projectId: _envWithFallback(
      'FIREBASE_ANDROID_PROJECT_ID',
      const String.fromEnvironment('FIREBASE_ANDROID_PROJECT_ID'),
      web.projectId,
    ),
    storageBucket: _envWithFallback(
      'FIREBASE_ANDROID_STORAGE_BUCKET',
      const String.fromEnvironment('FIREBASE_ANDROID_STORAGE_BUCKET'),
      web.storageBucket ?? '',
    ),
  );

  static String _envWithFallback(String key, String compileTimeValue, String fallback) {
    final value = _env(key, compileTimeValue);
    return value.isNotEmpty ? value : fallback;
  }

  static String _env(String key, String compileTimeValue) {
    if (compileTimeValue.isNotEmpty) {
      return compileTimeValue;
    }
    if (dotenv.isInitialized) {
      return dotenv.env[key] ?? '';
    }
    return '';
  }
}
