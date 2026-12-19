import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_error_redirect/models/fcm_message_record.dart';
import 'package:flutter_error_redirect/screens/app_error_classes_page.dart';
import 'package:flutter_error_redirect/screens/error_detail_page.dart';
import 'package:flutter_error_redirect/screens/firebase_debug_page.dart';
import 'package:flutter_error_redirect/screens/home_menu_page.dart';
import 'package:flutter_error_redirect/services/firebase_messaging_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fcm_record_factory.dart';

void main() {
  tearDown(() {
    savedFcmMessagesNotifier.value = <FcmMessageRecord>[];
    receivedFcmMessagesNotifier.value = <RemoteMessage>[];
  });

  testWidgets('renders grouped list first by app and collapsible class with message, file, line and detail view', (
    tester,
  ) async {
    savedFcmMessagesNotifier.value = [
      buildFcmRecord(
        id: 1,
        app: 'Laravel',
        errorClass: 'Firebase Test',
        message: 'First test message',
        title: '[Laravel] Firebase Test',
        extraData: {'file': '/app/Http/Controllers/TestController.php', 'line': '18'},
      ),
      buildFcmRecord(
        id: 2,
        app: 'Laravel',
        errorClass: 'Firebase Test',
        message: 'Second test message',
        title: '[Laravel] Firebase Test',
        extraData: {'file': '/app/Http/Controllers/TestController.php', 'line': '24'},
      ),
      FcmMessageRecord(
        id: 3,
        messageId: 'm3',
        title: '[MyApp] RuntimeException',
        body: 'Database down',
        data: const {
          'id': '0',
          'app': 'MyApp',
          'class': r'App\Exceptions\RuntimeException',
          'message': 'Database down',
          'file': '/app/Services/DbService.php',
          'line': '42',
          'deduplication_key': 'abc123def456',
          'trace': '#0 /app/Services/DbService.php(42): connect()',
          'count': '3',
          'url': 'https://myapp.test/orders',
          'method': 'POST',
          'user_id': '7',
          'ip': '127.0.0.1',
          'resolved_at': '2026-11-17T09:00:00+00:00',
          'created_at': '2026-11-17T08:51:59+00:00',
          'updated_at': '2026-11-17T08:55:00+00:00',
        },
        receivedAt: '2026-11-17T08:51:59+00:00',
      ),
    ];

    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    expect(find.text('Error Redirect'), findsOneWidget);
    expect(find.text('Received Messages (3)'), findsOneWidget);
    expect(find.text('Apps'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);

    // HomeMenuPage shows only the app list first (classes are on the next screen).
    expect(find.text('Laravel'), findsOneWidget);
    expect(find.text('MyApp'), findsOneWidget);
    expect(find.text('Firebase Test'), findsNothing);
    expect(find.text('RuntimeException'), findsNothing);

    // Tap MyApp to open AppErrorClassesPage with collapsible class items.
    await tester.tap(find.text('MyApp'));
    await tester.pumpAndSettle();

    expect(find.byType(AppErrorClassesPage), findsOneWidget);
    expect(find.text('RuntimeException'), findsOneWidget);

    // Messages are collapsed initially; expand RuntimeException to inspect message/file/line.
    expect(find.textContaining('/app/Services/DbService.php:42'), findsNothing);
    await tester.tap(find.text('RuntimeException'));
    await tester.pumpAndSettle();

    expect(find.text('Database down'), findsAtLeastNWidgets(1));
    expect(find.textContaining('/app/Services/DbService.php:42'), findsOneWidget);

    // Tap item to open ErrorDetailPage.
    await tester.tap(find.textContaining('/app/Services/DbService.php:42'));
    await tester.pumpAndSettle();

    expect(find.byType(ErrorDetailPage), findsOneWidget);
    expect(find.text('abc123def456'), findsOneWidget);
    expect(find.text('POST https://myapp.test/orders'), findsOneWidget);
    expect(find.text('127.0.0.1'), findsOneWidget);
    expect(find.text('2026-11-17T09:00:00+00:00'), findsOneWidget);
    expect(find.text('#0 /app/Services/DbService.php(42): connect()'), findsOneWidget);
  });

  testWidgets('Firebase Debug button navigates to FirebaseDebugPage', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Debug'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Firebase Debug'));
    await tester.pumpAndSettle();

    expect(find.byType(FirebaseDebugPage), findsOneWidget);
  });

  testWidgets('delete actions require confirmation before deleting', (tester) async {
    SharedPreferences.setMockInitialValues({});
    savedFcmMessagesNotifier.value = [
      buildFcmRecord(id: 1, app: 'Auth', errorClass: 'AuthException', message: 'Invalid token'),
    ];

    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete app messages'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm delete'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Auth'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete app messages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Auth'), findsNothing);
    expect(find.text('No FCM messages saved yet.'), findsOneWidget);
  });

  testWidgets('HomeMenuPage search filters apps', (tester) async {
    savedFcmMessagesNotifier.value = [
      buildFcmRecord(id: 1, app: 'AlphaApp', errorClass: 'RuntimeException', message: 'Alpha error'),
      buildFcmRecord(id: 2, app: 'BetaApp', errorClass: 'QueryException', message: 'Beta error'),
    ];

    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    expect(find.text('AlphaApp'), findsOneWidget);
    expect(find.text('BetaApp'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Beta');
    await tester.pumpAndSettle();

    expect(find.text('AlphaApp'), findsNothing);
    expect(find.text('BetaApp'), findsOneWidget);
  });

  testWidgets('switches bottom navigation tabs and opens sign-out modal', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('QR Login'), findsOneWidget);
    expect(find.text('Debug'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.text('QR Login'));
    await tester.pumpAndSettle();
    expect(find.text('Open QR Scanner'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('API Settings'), findsOneWidget);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsNothing);
  });
}
