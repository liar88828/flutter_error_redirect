import 'package:flutter_error_redirect/models/fcm_message_record.dart';

/// Builds a minimal [FcmMessageRecord] for widget and repository tests.
FcmMessageRecord buildFcmRecord({
  int? id,
  String? messageId,
  String app = 'Billing',
  String errorClass = 'TimeoutException',
  String message = 'Gateway timed out',
  String? title,
  Map<String, dynamic> extraData = const {},
  String receivedAt = '2026-12-19T10:00:00+00:00',
}) => FcmMessageRecord(
  id: id,
  messageId: messageId ?? (id == null ? null : 'm$id'),
  title: title ?? '[$app] $errorClass',
  body: message,
  data: {'id': '${id ?? 0}', 'app': app, 'class': errorClass, 'message': message, ...extraData},
  receivedAt: receivedAt,
);
