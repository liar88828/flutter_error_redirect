import 'package:flutter_error_redirect/widgets/confirm_delete_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('confirmErrorDelete', () {
    Future<bool?> openDialog(WidgetTester tester, {required int count, required String tap}) async {
      bool? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await confirmErrorDelete(context, targetLabel: 'Billing', count: count);
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm delete'), findsOneWidget);
      await tester.tap(find.text(tap));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('returns true on Delete', (tester) async {
      final result = await openDialog(tester, count: 3, tap: 'Delete');
      expect(result, isTrue);
    });

    testWidgets('returns false on Cancel', (tester) async {
      final result = await openDialog(tester, count: 1, tap: 'Cancel');
      expect(result, isFalse);
    });

    testWidgets('shows singular "error" for count 1 and plural otherwise', (tester) async {
      Future<void> open(int count) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => confirmErrorDelete(context, targetLabel: 'Billing', count: count),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      }

      await open(1);
      expect(find.textContaining('(1 error)'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await open(3);
      expect(find.textContaining('(3 errors)'), findsOneWidget);
    });
  });
}
