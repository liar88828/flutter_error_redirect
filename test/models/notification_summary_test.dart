import 'package:flutter_error_redirect/models/notification_summary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NotificationSummary', () {
    test('fromJson parses count and latest payload', () {
      final summary = NotificationSummary.fromJson({
        'count': 4,
        'latest': {
          'id': 99,
          'class': r'App\Exceptions\PaymentException',
          'app': 'Billing',
          'message': 'Card declined',
        },
      });

      expect(summary.count, 4);
      expect(summary.latest, isNotNull);
      expect(summary.latest!.id, 99);
      expect(summary.latest!.className, r'App\Exceptions\PaymentException');
      expect(summary.latest!.app, 'Billing');
      expect(summary.latest!.message, 'Card declined');
    });

    test('fromJson handles missing count and null latest', () {
      final summary = NotificationSummary.fromJson({});

      expect(summary.count, 0);
      expect(summary.latest, isNull);
    });

    test('NotificationLatest.fromJson defaults missing class and message to empty strings', () {
      final latest = NotificationLatest.fromJson({'id': 7});

      expect(latest.id, 7);
      expect(latest.className, '');
      expect(latest.app, isNull);
      expect(latest.message, '');
    });
  });
}
