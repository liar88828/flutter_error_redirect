import 'package:material_ui/material_ui.dart';
import 'package:flutter_error_redirect/models/fcm_message_record.dart';
import 'package:flutter_error_redirect/screens/firebase_debug_page.dart';
import 'package:flutter_error_redirect/screens/home_menu_page.dart';
import 'package:flutter_error_redirect/services/firebase_messaging_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    savedFcmMessagesNotifier.value = <FcmMessageRecord>[];
  });

  testWidgets('renders Firebase home menu and grouped messages by title', (tester) async {
    savedFcmMessagesNotifier.value = const <FcmMessageRecord>[
      FcmMessageRecord(
        id: 1,
        messageId: 'm1',
        title: '[Laravel] Firebase Test',
        body: 'First test message',
        data: {'topic': 'error-logs'},
        receivedAt: '2026-11-17T08:49:59+00:00',
      ),
      FcmMessageRecord(
        id: 2,
        messageId: 'm2',
        title: '[Laravel] Firebase Test',
        body: 'Second test message',
        data: {'topic': 'error-logs'},
        receivedAt: '2026-11-17T08:50:59+00:00',
      ),
      FcmMessageRecord(
        id: 3,
        messageId: 'm3',
        title: '[MyApp] RuntimeException',
        body: 'Database down',
        data: {'id': '3'},
        receivedAt: '2026-11-17T08:51:59+00:00',
      ),
    ];

    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    expect(find.text('Error Redirect'), findsOneWidget);
    expect(find.text('Firebase Notifications'), findsOneWidget);
    expect(find.text('Received Messages (3)'), findsOneWidget);
    expect(find.text('[Laravel] Firebase Test'), findsOneWidget);
    expect(find.text('[MyApp] RuntimeException'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('Firebase Debug button navigates to FirebaseDebugPage', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Firebase Debug'));
    await tester.pumpAndSettle();

    expect(find.byType(FirebaseDebugPage), findsOneWidget);
  });
}
