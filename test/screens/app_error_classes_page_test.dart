import 'package:flutter_error_redirect/models/fcm_message_record.dart';
import 'package:flutter_error_redirect/screens/app_error_classes_page.dart';
import 'package:flutter_error_redirect/services/firebase_messaging_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fcm_record_factory.dart';

void main() {
  tearDown(() {
    savedFcmMessagesNotifier.value = <FcmMessageRecord>[];
  });

  group('AppErrorClassesPage', () {
    testWidgets('shows empty state when no errors exist for app', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: AppErrorClassesPage(appName: 'MissingApp')));
      await tester.pumpAndSettle();

      expect(find.text('No errors for MissingApp'), findsOneWidget);
    });

    testWidgets('filters classes and items by search query', (tester) async {
      savedFcmMessagesNotifier.value = [
        buildFcmRecord(
          id: 1,
          app: 'Billing',
          errorClass: 'TimeoutException',
          message: 'Gateway timed out',
          extraData: {'file': '/app/Services/Stripe.php', 'line': '55'},
        ),
        buildFcmRecord(
          id: 2,
          app: 'Billing',
          errorClass: 'ValidationException',
          message: 'Invalid coupon code',
          extraData: {'file': '/app/Http/Requests/CouponRequest.php', 'line': '19'},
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

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('TimeoutException'), findsOneWidget);
      expect(find.text('ValidationException'), findsOneWidget);
    });

    testWidgets('filters by severity chip (emergency..debug)', (tester) async {
      savedFcmMessagesNotifier.value = [
        buildFcmRecord(
          id: 1,
          app: 'Core',
          errorClass: 'DiskException',
          message: 'Disk full',
          extraData: {'level': 'critical'},
        ),
        buildFcmRecord(
          id: 2,
          app: 'Core',
          errorClass: 'CacheNotice',
          message: 'Cache warmed',
          extraData: {'level': 'info'},
        ),
      ];

      await tester.pumpWidget(const MaterialApp(home: AppErrorClassesPage(appName: 'Core')));
      await tester.pumpAndSettle();

      expect(find.text('DiskException'), findsOneWidget);
      expect(find.text('CacheNotice'), findsOneWidget);

      await tester.tap(find.text('Critical (1)'));
      await tester.pumpAndSettle();

      expect(find.text('DiskException'), findsOneWidget);
      expect(find.text('CacheNotice'), findsNothing);

      await tester.tap(find.text('Emergency'));
      await tester.pumpAndSettle();

      expect(find.text('No emergency errors found'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();

      expect(find.text('DiskException'), findsOneWidget);
      expect(find.text('CacheNotice'), findsOneWidget);

      await tester.tap(find.byTooltip('Delete class group').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
    });
  });
}
