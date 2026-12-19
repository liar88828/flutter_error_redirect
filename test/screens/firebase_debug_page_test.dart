import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_error_redirect/models/api_config.dart';
import 'package:flutter_error_redirect/repositories/api_config_repository_provider.dart';
import 'package:flutter_error_redirect/screens/app_error_classes_page.dart';
import 'package:flutter_error_redirect/screens/firebase_debug_page.dart';
import 'package:flutter_error_redirect/services/firebase_messaging_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _notifChannel = MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _notifChannel,
      (call) async {
        if (call.method == 'initialize') return true;
        return null;
      },
    );
  });

  tearDown(() {
    receivedFcmMessagesNotifier.value = <RemoteMessage>[];
    fcmTokenNotifier.value = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _notifChannel,
      null,
    );
  });

  group('FirebaseDebugPage', () {
    testWidgets('renders Firebase Debug title', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: FirebaseDebugPage()));
      await tester.pumpAndSettle();

      expect(find.text('Firebase Debug'), findsOneWidget);
    });

    testWidgets('reuses ErrorAppListCard and drills down to classes and detail', (tester) async {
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

    testWidgets('checks Laravel Firebase status and sends test FCM via Laravel', (tester) async {
      await apiConfigRepository.create(
        const ApiConfig(name: 'LocalTest', apiUrl: 'http://mock.test/api', apiToken: 'tok', isActive: true),
      );

      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: FirebaseDebugPage()));
        await tester.pumpAndSettle();

        final listScrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(find.text('GET Firebase Status'), 300, scrollable: listScrollable);
        await tester.ensureVisible(find.text('GET Firebase Status'));
        await tester.tap(find.text('GET Firebase Status'));
        await tester.pumpAndSettle();

        expect(find.textContaining('"configured":true'), findsOneWidget);

        await tester.scrollUntilVisible(find.text('POST Send FCM via Laravel'), 200, scrollable: listScrollable);
        await tester.ensureVisible(find.text('POST Send FCM via Laravel'));
        await tester.tap(find.text('POST Send FCM via Laravel'));
        await tester.pumpAndSettle();

        expect(find.textContaining('"sent":true'), findsOneWidget);
      }, () => MockClient((request) async {
            if (request.url.path.endsWith('/firebase/status')) {
              return http.Response(jsonEncode({'configured': true}), 200);
            }
            if (request.url.path.endsWith('/firebase/test')) {
              return http.Response(jsonEncode({'sent': true}), 200);
            }
            return http.Response('Not found', 404);
          }));
    });

    testWidgets('simulates receive and validates invalid JSON data', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: FirebaseDebugPage()));
      await tester.pumpAndSettle();

      final listScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('Simulate Receive'), 300, scrollable: listScrollable);
      await tester.ensureVisible(find.text('Simulate Receive'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simulate Receive'));
      await tester.pumpAndSettle();

      expect(receivedFcmMessagesNotifier.value, hasLength(1));

      final dataField = find.widgetWithText(TextField, 'Data Payload (JSON for local simulation)');
      await tester.ensureVisible(dataField);
      await tester.enterText(dataField, '{invalid json');
      await tester.ensureVisible(find.text('Simulate Receive'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simulate Receive'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Invalid Data JSON'), findsOneWidget);
    });

    testWidgets('copies FCM token and switches Device Token / Topic segment', (tester) async {
      fcmTokenNotifier.value = 'device-fcm-token-xyz';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => null,
      );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await tester.pumpWidget(const MaterialApp(home: FirebaseDebugPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copy Token'));
      await tester.pumpAndSettle();
      expect(find.text('FCM token copied'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Topic'), 300, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Topic'));
      await tester.tap(find.text('Topic'));
      await tester.pumpAndSettle();
      expect(find.text('Topic Name'), findsOneWidget);
    });
  });
}
