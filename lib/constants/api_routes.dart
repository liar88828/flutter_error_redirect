class ApiRoutes {
  const ApiRoutes._();

  static const String ping = 'ping';
  static const String errorLogs = 'error-logs';
  static const String newErrorLogs = '$errorLogs/new';
  static const String latestErrorLogId = '$errorLogs/latest-id';
  static const String notificationCount = '$errorLogs/notifications/count';
  static const String firebaseStatus = '$errorLogs/firebase/status';
  static const String firebaseTest = '$errorLogs/firebase/test';

  static String errorLogById(Object id) => '$errorLogs/$id';

  static Uri buildUri(String apiBaseUrl, String endpoint, {Map<String, String>? queryParameters}) {
    final baseUri = Uri.parse(apiBaseUrl.trim().replaceFirst(RegExp(r'/+$'), ''));
    final endpointPath = endpoint.replaceFirst(RegExp(r'^/+'), '');
    return baseUri.replace(
      pathSegments: [...baseUri.pathSegments, ...endpointPath.split('/').where((segment) => segment.isNotEmpty)],
      queryParameters: queryParameters,
    );
  }

  static Uri pingUri(String apiBaseUrl) => buildUri(apiBaseUrl, ping);

  static Uri errorLogsUri(String apiBaseUrl, {int page = 1}) =>
      buildUri(apiBaseUrl, errorLogs, queryParameters: {'page': '$page'});

  static Uri newErrorLogsUri(String apiBaseUrl, {required int afterId}) =>
      buildUri(apiBaseUrl, newErrorLogs, queryParameters: {'after_id': '$afterId'});

  static Uri latestErrorLogIdUri(String apiBaseUrl) => buildUri(apiBaseUrl, latestErrorLogId);

  static Uri errorLogByIdUri(String apiBaseUrl, Object id) => buildUri(apiBaseUrl, errorLogById('$id'));

  static Uri resolveErrorLogUri(String apiBaseUrl, Object id) => buildUri(apiBaseUrl, '${errorLogById('$id')}/resolve');

  static Uri deleteErrorLogUri(String apiBaseUrl, Object id) => buildUri(apiBaseUrl, errorLogById('$id'));

  static Uri notificationCountUri(String apiBaseUrl) => buildUri(apiBaseUrl, notificationCount);

  static Uri firebaseStatusUri(String apiBaseUrl) => buildUri(apiBaseUrl, firebaseStatus);

  static Uri firebaseTestUri(String apiBaseUrl) => buildUri(apiBaseUrl, firebaseTest);
}
