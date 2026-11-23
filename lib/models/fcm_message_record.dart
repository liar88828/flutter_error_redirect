import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';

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
}
