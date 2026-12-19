import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_error_redirect/constants/api_routes.dart';

void main() {
  const apiUrl = 'http://some-api.test/api/';

  test('route constants mirror the Laravel API routes', () {
    expect(ApiRoutes.ping, 'ping');
    expect(ApiRoutes.errorLogs, 'error-logs');
    expect(ApiRoutes.newErrorLogs, 'error-logs/new');
    expect(ApiRoutes.latestErrorLogId, 'error-logs/latest-id');

    expect(ApiRoutes.pingUri(apiUrl).toString(), 'http://some-api.test/api/ping');
    expect(ApiRoutes.errorLogsUri(apiUrl, page: 3).toString(), 'http://some-api.test/api/error-logs?page=3');
    expect(
      ApiRoutes.newErrorLogsUri(apiUrl, afterId: 51).toString(),
      'http://some-api.test/api/error-logs/new?after_id=51',
    );
    expect(ApiRoutes.latestErrorLogIdUri(apiUrl).toString(), 'http://some-api.test/api/error-logs/latest-id');
    expect(ApiRoutes.errorLogByIdUri(apiUrl, 7).toString(), 'http://some-api.test/api/error-logs/7');
    expect(ApiRoutes.resolveErrorLogUri(apiUrl, 7).toString(), 'http://some-api.test/api/error-logs/7/resolve');
    expect(ApiRoutes.deleteErrorLogUri(apiUrl, 7).toString(), 'http://some-api.test/api/error-logs/7');
    expect(ApiRoutes.notificationCount, 'error-logs/notifications/count');
    expect(ApiRoutes.firebaseStatus, 'error-logs/firebase/status');
    expect(ApiRoutes.firebaseTest, 'error-logs/firebase/test');
    expect(
      ApiRoutes.notificationCountUri(apiUrl).toString(),
      'http://some-api.test/api/error-logs/notifications/count',
    );
    expect(ApiRoutes.firebaseStatusUri(apiUrl).toString(), 'http://some-api.test/api/error-logs/firebase/status');
    expect(ApiRoutes.firebaseTestUri(apiUrl).toString(), 'http://some-api.test/api/error-logs/firebase/test');
  });

  test('URI builder preserves API base path and encodes parameters', () {
    expect(
      ApiRoutes.newErrorLogsUri('https://host.example/root/api', afterId: 23).toString(),
      'https://host.example/root/api/error-logs/new?after_id=23',
    );
    expect(
      ApiRoutes.errorLogByIdUri(apiUrl, 'id with spaces').toString(),
      'http://some-api.test/api/error-logs/id%20with%20spaces',
    );
  });
}
