import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions? get currentPlatform {
    if (kIsWeb) {
      return web;
    }

    // Native platforms (Android, iOS, macOS) use their platform config files
    // (google-services.json / GoogleService-Info.plist) unless explicitly added here.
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
