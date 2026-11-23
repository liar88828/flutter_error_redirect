import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_error_redirect/models/fcm_message_record.dart';
import 'package:flutter_error_redirect/screens/app_error_classes_page.dart';
import 'package:flutter_error_redirect/screens/error_detail_page.dart';
import 'package:flutter_error_redirect/screens/firebase_debug_page.dart';
import 'package:flutter_error_redirect/screens/home_menu_page.dart';
import 'package:flutter_error_redirect/services/firebase_messaging_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    savedFcmMessagesNotifier.value = <FcmMessageRecord>[];
    receivedFcmMessagesNotifier.value = <RemoteMessage>[];
  });

  testWidgets('renders grouped list first by app and collapsible class with message, file, line and detail view', (
    tester,
  ) async {
    savedFcmMessagesNotifier.value = const <FcmMessageRecord>[
      FcmMessageRecord(
        id: 1,
        messageId: 'm1',
        title: '[Laravel] Firebase Test',
        body: 'First test message',
        data: {
          'id': '0',
          'app': 'Laravel',
          'class': 'Firebase Test',
          'message': 'First test message',
          'file': '/app/Http/Controllers/TestController.php',
          'line': '18',
        },
        receivedAt: '2026-11-17T08:49:59+00:00',
      ),
      FcmMessageRecord(
        id: 2,
        messageId: 'm2',
        title: '[Laravel] Firebase Test',
        body: 'Second test message',
        data: {
          'id': '0',
          'app': 'Laravel',
          'class': 'Firebase Test',
          'message': 'Second test message',
          'file': '/app/Http/Controllers/TestController.php',
          'line': '24',
        },
        receivedAt: '2026-11-17T08:50:59+00:00',
      ),
      FcmMessageRecord(
        id: 3,
        messageId: 'm3',
        title: '[MyApp] RuntimeException',
        body: 'Database down',
        data: {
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
    expect(find.text('Firebase Notifications'), findsOneWidget);
    expect(find.text('Firebase Notifications'), findsNothing);
    expect(find.text('Firebase Debug'), findsOneWidget);
    expect(find.byTooltip('Tap test'), findsOneWidget);

    // Firebase Notifications card is rendered above Received Messages card.
    final listTop = tester.getTopLeft(find.text('Received Messages (3)')).dy;
    final firebaseTop = tester.getTopLeft(find.text('Firebase Notifications')).dy;
    expect(firebaseTop, lessThan(listTop));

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

    // Tap item to open ErrorDetailPage with columns L12-L27.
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

    await tester.tap(find.text('Firebase Debug'));
    await tester.pumpAndSettle();

    expect(find.byType(FirebaseDebugPage), findsOneWidget);
  });

  testWidgets('FirebaseDebugPage reuses ErrorAppListCard and drills down to classes and detail', (tester) async {
    receivedFcmMessagesNotifier.value = const <RemoteMessage>[
      RemoteMessage(
        messageId: 'rt-1',
        notification: RemoteNotification(title: '[ShopAPI] QueryException', body: 'Deadlock found'),
        data: {
          'id': '0',
          'app': 'ShopAPI',
          'class': r'Illuminate\Database\QueryException',
          'message': 'Deadlock found',
          'file': '/app/Models/Order.php',
          'line': '99',
        },
      ),
    ];

    await tester.pumpWidget(const MaterialApp(home: FirebaseDebugPage()));
    await tester.pumpAndSettle();

    final listScrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Received FCM Messages (1)'), 300, scrollable: listScrollable);
    expect(find.text('Received FCM Messages (1)'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('ShopAPI'), 200, scrollable: listScrollable);
    await tester.tap(find.text('ShopAPI'));
    await tester.pumpAndSettle();

    expect(find.byType(AppErrorClassesPage), findsOneWidget);
    await tester.tap(find.text('QueryException'));
    await tester.pumpAndSettle();

    expect(find.textContaining('/app/Models/Order.php:99'), findsOneWidget);
  });

  testWidgets('AppErrorClassesPage filters classes and items by search query', (tester) async {
    savedFcmMessagesNotifier.value = const <FcmMessageRecord>[
      FcmMessageRecord(
        id: 1,
        messageId: 's1',
        title: '[Billing] TimeoutException',
        body: 'Gateway timed out',
        data: {
          'id': '1',
          'app': 'Billing',
          'class': 'TimeoutException',
          'message': 'Gateway timed out',
          'file': '/app/Services/Stripe.php',
          'line': '55',
        },
        receivedAt: '2026-11-17T08:49:59+00:00',
      ),
      FcmMessageRecord(
        id: 2,
        messageId: 's2',
        title: '[Billing] ValidationException',
        body: 'Invalid coupon code',
        data: {
          'id': '2',
          'app': 'Billing',
          'class': 'ValidationException',
          'message': 'Invalid coupon code',
          'file': '/app/Http/Requests/CouponRequest.php',
          'line': '19',
        },
        receivedAt: '2026-11-17T08:50:59+00:00',
      ),
    ];

    await tester.pumpWidget(const MaterialApp(home: AppErrorClassesPage(appName: 'Billing')));
    await tester.pumpAndSettle();

    expect(find.text('TimeoutException'), findsOneWidget);
    expect(find.text('ValidationException'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'CouponRequest.php');
    await tester.pumpAndSettle();

    expect(find.text('TimeoutException'), findsNothing);
    expect(find.text('ValidationException'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'does-not-exist');
    await tester.pumpAndSettle();

    expect(find.text('No matching errors for "does-not-exist"'), findsOneWidget);
  });

  testWidgets('delete actions require confirmation before deleting', (tester) async {
    SharedPreferences.setMockInitialValues({});
    savedFcmMessagesNotifier.value = const <FcmMessageRecord>[
      FcmMessageRecord(
        id: 1,
        messageId: 'd1',
        title: '[Auth] AuthException',
        body: 'Invalid token',
        data: {
          'id': '1',
          'app': 'Auth',
          'class': 'AuthException',
          'message': 'Invalid token',
          'file': '/app/Auth.php',
          'line': '10',
        },
        receivedAt: '2026-11-17T08:49:59+00:00',
      ),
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
    savedFcmMessagesNotifier.value = const <FcmMessageRecord>[
      FcmMessageRecord(
        id: 1,
        messageId: 'a1',
        title: '[AlphaApp] RuntimeException',
        body: 'Alpha error',
        data: {'id': '1', 'app': 'AlphaApp', 'class': 'RuntimeException', 'message': 'Alpha error'},
        receivedAt: '2026-11-17T08:49:59+00:00',
      ),
      FcmMessageRecord(
        id: 2,
        messageId: 'b1',
        title: '[BetaApp] QueryException',
        body: 'Beta error',
        data: {'id': '2', 'app': 'BetaApp', 'class': 'QueryException', 'message': 'Beta error'},
        receivedAt: '2026-11-17T08:50:59+00:00',
      ),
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
}
