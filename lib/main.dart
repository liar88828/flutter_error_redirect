import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/api.dart';
import 'firebase_options.dart';
import 'screens/root_screen.dart';
import 'services/error_polling_service.dart';
import 'services/firebase_messaging_service.dart';
import 'services/platform_polling_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // Allow running with --dart-define-from-file=.env even if .env asset is absent.
  }

  try {
    await AuthApiConfig.load();
  } catch (_) {}

  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    }
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: const AndroidPlayIntegrityProvider(),
        providerApple: const AppleAppAttestProvider(),
      );
    }
  } catch (e) {
    debugPrint('[Firebase] Initialization/AppCheck skipped or failed: $e');
  }

  // Initialize notifications for platforms.
  // Note: flutter_local_notifications has very limited/different setup for Web.
  // Make sure your initNotif() handles web gracefully (or ignores it).
  await initNotif();

  await loadSavedFcmMessages();

  await initFirebaseMessaging();

  await startPlatformPolling();

  runApp(
    ProviderScope(
      child: MaterialApp(
        navigatorKey: navigatorKey,
        title: 'Error Logs',
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.red),
        home: const Root(),
      ),
    ),
  );
}
