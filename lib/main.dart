import 'package:flutter/material.dart';

import 'screens/home_menu_page.dart';
import 'services/error_polling_service.dart';
import 'services/platform_polling_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize notifications for platforms.
  // Note: flutter_local_notifications has very limited/different setup for Web.
  // Make sure your initNotif() handles web gracefully (or ignores it).
  await initNotif();

  await startPlatformPolling();

  runApp(
    MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Error Logs',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.red),
      home: const HomeMenuPage(),
    ),
  );
}
