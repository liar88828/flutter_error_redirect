import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_error_redirect/models/error_log.dart';

void main() {
  test('parses and serializes an error-log response', () {
    final json = <String, dynamic>{
      'id': 42,
      'app': 'orders-api',
      'class': 'App\\Exceptions\\PaymentException',
      'message': 'Payment failed',
      'file': '/srv/app/PaymentService.php',
      'line': 87,
      'trace': 'stack trace text',
      'url': 'https://orders.example/checkout',
      'method': 'POST',
      'user_id': 9,
      'ip': '192.0.2.15',
      'count': 3,
      'context': {'order_id': 71, 'retryable': false},
      'created_at': '2026-10-05T12:00:00Z',
      'updated_at': '2026-10-05T12:05:00Z',
      'user': {'id': 9, 'name': 'Taylor'},
    };

    final errorLog = ErrorLog.fromJson(json);

    expect(errorLog.id, 42);
    expect(errorLog.className, 'App\\Exceptions\\PaymentException');
    expect(errorLog.context?['order_id'], 71);
    expect(errorLog.user?.name, 'Taylor');
    expect(errorLog.toJson(), json);
  });

  test('supports nullable API response fields', () {
    final errorLog = ErrorLog.fromJson({
      'id': 1,
      'app': null,
      'class': 'RuntimeException',
      'message': 'Failed',
      'file': '/srv/app/file.php',
      'line': 1,
      'trace': '',
      'url': null,
      'method': null,
      'user_id': null,
      'ip': null,
      'count': 1,
      'context': null,
      'created_at': '2026-10-05T12:00:00Z',
      'updated_at': '2026-10-05T12:00:00Z',
      'user': null,
    });

    expect(errorLog.app, isNull);
    expect(errorLog.url, isNull);
    expect(errorLog.userId, isNull);
    expect(errorLog.context, isNull);
    expect(errorLog.user, isNull);
  });

  test('tolerates null string values in sparse API records', () {
    final errorLog = ErrorLog.fromJson({
      'id': 7,
      'app': null,
      'class': null,
      'message': null,
      'file': null,
      'line': 0,
      'trace': null,
      'url': null,
      'method': null,
      'user_id': null,
      'ip': null,
      'count': 1,
      'context': null,
      'created_at': null,
      'updated_at': null,
      'user': {'id': 2, 'name': null},
    });

    expect(errorLog.className, 'Unknown error');
    expect(errorLog.message, isEmpty);
    expect(errorLog.file, 'Unknown file');
    expect(errorLog.trace, isEmpty);
    expect(errorLog.createdAt, isEmpty);
    expect(errorLog.user?.name, 'Unknown user');
  });

  test('parses string-encoded and plain-text context values', () {
    Map<String, dynamic> responseWithContext(Object? context) => {
      'id': 8,
      'app': null,
      'class': 'RuntimeException',
      'message': 'Failed',
      'file': 'file.php',
      'line': 1,
      'trace': '',
      'url': null,
      'method': null,
      'user_id': null,
      'ip': null,
      'count': 1,
      'context': context,
      'created_at': '',
      'updated_at': '',
      'user': null,
    };

    final encodedContext = ErrorLog.fromJson(responseWithContext('{"request_id":"r1","attempt":2}'));
    final plainContext = ErrorLog.fromJson(responseWithContext('context unavailable'));

    expect(encodedContext.context, {'request_id': 'r1', 'attempt': 2});
    expect(plainContext.context, {'value': 'context unavailable'});
  });
}
