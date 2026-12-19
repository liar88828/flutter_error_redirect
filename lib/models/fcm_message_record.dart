import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';

import 'error_log.dart';

class FcmMessageRecord {
  const FcmMessageRecord({
    this.id,
    this.messageId,
    required this.title,
    required this.body,
    required this.data,
    required this.receivedAt,
  });

  final int? id;
  final String? messageId;
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final String receivedAt;

  static final RegExp _bracketPrefixRegex = RegExp(r'^\[([^\]]+)\]\s*(.*)$');

  int? get errorLogId => int.tryParse(data['id']?.toString() ?? '');

  String get appName {
    final fromData = data['app']?.toString().trim() ?? '';
    if (fromData.isNotEmpty) return fromData;

    final match = _bracketPrefixRegex.firstMatch(title.trim());
    final fromTitle = match?.group(1)?.trim() ?? '';
    if (fromTitle.isNotEmpty) return fromTitle;

    return 'General';
  }

  String get errorClass {
    final fromData = data['class']?.toString().trim() ?? '';
    if (fromData.isNotEmpty) return fromData;

    final match = _bracketPrefixRegex.firstMatch(title.trim());
    final rest = match?.group(2)?.trim() ?? '';
    if (rest.isNotEmpty) return rest;

    final trimmedTitle = title.trim();
    return trimmedTitle.isNotEmpty ? trimmedTitle : 'Unknown Error';
  }

  String get shortErrorClass => errorClass.split(r'\').last;

  String get errorMessage {
    final fromData = data['message']?.toString().trim() ?? '';
    if (fromData.isNotEmpty) return fromData;
    return body;
  }

  String get errorFile => data['file']?.toString().trim() ?? '';

  String get errorLine => data['line']?.toString().trim() ?? '';

  String get logLevel {
    for (final key in const ['level', 'severity', 'level_name', 'type']) {
      final value = data[key]?.toString().trim().toLowerCase() ?? '';
      if (value.isNotEmpty) return value;
    }
    final combined = '$title $errorClass $errorMessage'.toLowerCase();
    for (final level in const ['emergency', 'alert', 'critical', 'error', 'warning', 'notice', 'info', 'debug']) {
      if (RegExp('\\b$level\\b').hasMatch(combined)) return level;
    }
    return '';
  }

  String get fileLocation {
    if (errorFile.isNotEmpty && errorLine.isNotEmpty) return '$errorFile:$errorLine';
    if (errorFile.isNotEmpty) return errorFile;
    if (errorLine.isNotEmpty) return 'line $errorLine';
    return '';
  }

  ErrorLog toErrorLog() {
    String? nonEmpty(Object? value) {
      final text = value?.toString().trim() ?? '';
      return text.isEmpty ? null : text;
    }

    return ErrorLog(
      id: errorLogId ?? id ?? 0,
      app: appName,
      className: errorClass,
      message: errorMessage,
      file: errorFile.isNotEmpty ? errorFile : 'Unknown file',
      line: int.tryParse(errorLine) ?? 0,
      deduplicationKey: nonEmpty(data['deduplication_key']),
      trace: data['trace']?.toString() ?? '',
      url: nonEmpty(data['url']),
      method: nonEmpty(data['method']),
      userId: int.tryParse(data['user_id']?.toString() ?? ''),
      ip: nonEmpty(data['ip']),
      count: int.tryParse(data['count']?.toString() ?? '') ?? 1,
      context: data.isEmpty ? null : data,
      resolvedAt: nonEmpty(data['resolved_at']),
      createdAt: nonEmpty(data['created_at']) ?? receivedAt,
      updatedAt: nonEmpty(data['updated_at']) ?? receivedAt,
      user: null,
    );
  }

  factory FcmMessageRecord.fromRemoteMessage(RemoteMessage message, {DateTime? now}) {
    final data = Map<String, dynamic>.from(message.data);
    final appName = data['app']?.toString();
    final errorClass = data['class']?.toString().split(r'\').last;
    final fallbackTitle = (errorClass != null && errorClass.isNotEmpty)
        ? '${appName != null && appName.isNotEmpty ? '[$appName] ' : ''}$errorClass'
        : 'Error Alert';

    final title = (message.notification?.title?.trim().isNotEmpty ?? false)
        ? message.notification!.title!.trim()
        : fallbackTitle;
    final body = (message.notification?.body?.trim().isNotEmpty ?? false)
        ? message.notification!.body!.trim()
        : (data['message']?.toString() ?? 'A new message was received.');

    return FcmMessageRecord(
      messageId: message.messageId,
      title: title,
      body: body,
      data: data,
      receivedAt: (message.sentTime ?? now ?? DateTime.now()).toIso8601String(),
    );
  }

  factory FcmMessageRecord.fromMap(Map<String, Object?> map) {
    final rawData = map['data_json']?.toString() ?? '{}';
    Map<String, dynamic> decodedData = <String, dynamic>{};
    try {
      final decoded = jsonDecode(rawData);
      if (decoded is Map) {
        decodedData = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}

    return FcmMessageRecord(
      id: (map['id'] as num?)?.toInt(),
      messageId: map['message_id']?.toString(),
      title: map['title']?.toString() ?? 'Error Alert',
      body: map['body']?.toString() ?? '',
      data: decodedData,
      receivedAt: map['received_at']?.toString() ?? '',
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    if (id != null) 'id': id,
    'message_id': messageId,
    'title': title,
    'body': body,
    'data_json': jsonEncode(data),
    'received_at': receivedAt,
  };

  FcmMessageRecord copyWith({int? id}) => FcmMessageRecord(
    id: id ?? this.id,
    messageId: messageId,
    title: title,
    body: body,
    data: data,
    receivedAt: receivedAt,
  );

  static Map<String, List<FcmMessageRecord>> groupByTitle(List<FcmMessageRecord> messages) {
    final grouped = <String, List<FcmMessageRecord>>{};
    for (final record in messages) {
      grouped.putIfAbsent(record.title, () => <FcmMessageRecord>[]).add(record);
    }
    return grouped;
  }

  static Map<String, Map<String, List<FcmMessageRecord>>> groupByAppAndClass(List<FcmMessageRecord> messages) {
    final grouped = <String, Map<String, List<FcmMessageRecord>>>{};
    for (final record in messages) {
      final byClass = grouped.putIfAbsent(record.appName, () => <String, List<FcmMessageRecord>>{});
      byClass.putIfAbsent(record.errorClass, () => <FcmMessageRecord>[]).add(record);
    }
    return grouped;
  }
}
