import 'package:flutter_error_redirect/models/fcm_message_record.dart';
import 'package:flutter_error_redirect/widgets/error_app_list_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fcm_record_factory.dart';

void main() {
  Widget host({
    required List<FcmMessageRecord> messages,
    ValueChanged<String>? onTapApp,
    VoidCallback? onClear,
    ValueChanged<List<FcmMessageRecord>>? onDelete,
  }) => MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: ErrorAppListCard(
          messages: messages,
          title: 'Received Messages',
          onTapApp: onTapApp ?? (_) {},
          onClear: onClear,
          onDeleteAppMessages: onDelete,
        ),
      ),
    ),
  );

  group('ErrorAppListCard', () {
    testWidgets('shows empty text when there are no messages', (tester) async {
      await tester.pumpWidget(host(messages: const []));

      expect(find.text('Received Messages (0)'), findsOneWidget);
      expect(find.text('No FCM messages saved yet.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('lists apps with class and error counts and handles tap', (tester) async {
      String? tapped;
      await tester.pumpWidget(
        host(
          messages: [
            buildFcmRecord(id: 1, app: 'Billing', errorClass: 'TimeoutException'),
            buildFcmRecord(id: 2, app: 'Billing', errorClass: 'ValidationException', message: 'Bad coupon'),
            buildFcmRecord(id: 3, app: 'Auth', errorClass: 'AuthException', message: 'Invalid token'),
          ],
          onTapApp: (app) => tapped = app,
        ),
      );

      expect(find.text('Billing'), findsOneWidget);
      expect(find.text('Auth'), findsOneWidget);
      expect(find.text('2 classes · 2 errors'), findsOneWidget);
      expect(find.text('1 class · 1 error'), findsOneWidget);

      await tester.tap(find.text('Billing'));
      expect(tapped, 'Billing');
    });

    testWidgets('search filters apps and shows a clear-search empty state', (tester) async {
      await tester.pumpWidget(
        host(
          messages: [
            buildFcmRecord(id: 1, app: 'Billing', errorClass: 'TimeoutException'),
            buildFcmRecord(id: 2, app: 'Auth', errorClass: 'AuthException', message: 'Invalid token'),
          ],
        ),
      );

      await tester.enterText(find.byType(TextField), 'invalid token');
      await tester.pump();
      expect(find.text('Billing'), findsNothing);
      expect(find.text('Auth'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump();
      expect(find.text('No matching apps for "zzz"'), findsOneWidget);

      await tester.tap(find.text('Clear search'));
      await tester.pump();
      expect(find.text('Billing'), findsOneWidget);
      expect(find.text('Auth'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Timeout');
      await tester.pump();
      expect(find.text('Auth'), findsNothing);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      expect(find.text('Billing'), findsOneWidget);
      expect(find.text('Auth'), findsOneWidget);
    });

    testWidgets('Refresh button calls onRefresh', (tester) async {
      var refreshed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ErrorAppListCard(
                messages: [buildFcmRecord(id: 1)],
                title: 'Received Messages',
                onTapApp: (_) {},
                onRefresh: () => refreshed = true,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Refresh'));
      expect(refreshed, isTrue);
    });

    testWidgets('delete app messages requires confirmation', (tester) async {
      List<FcmMessageRecord>? deleted;
      await tester.pumpWidget(
        host(
          messages: [buildFcmRecord(id: 1)],
          onDelete: (items) => deleted = items,
        ),
      );

      await tester.tap(find.byTooltip('Delete app messages'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(deleted, isNull);

      await tester.tap(find.byTooltip('Delete app messages'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(deleted, hasLength(1));
    });

    testWidgets('Clear button calls onClear only after confirmation', (tester) async {
      var cleared = false;
      await tester.pumpWidget(
        host(
          messages: [buildFcmRecord(id: 1)],
          onClear: () => cleared = true,
        ),
      );

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(cleared, isTrue);
    });
  });
}
