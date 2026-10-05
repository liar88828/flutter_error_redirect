class NotificationSummary {
  const NotificationSummary({required this.count, this.latest});

  final int count;
  final NotificationLatest? latest;

  factory NotificationSummary.fromJson(Map<String, dynamic> json) => NotificationSummary(
    count: (json['count'] as num?)?.toInt() ?? 0,
    latest: json['latest'] == null
        ? null
        : NotificationLatest.fromJson(Map<String, dynamic>.from(json['latest'] as Map)),
  );
}

class NotificationLatest {
  const NotificationLatest({required this.id, required this.className, this.app, this.message = ''});

  final int id;
  final String className;
  final String? app;
  final String message;

  factory NotificationLatest.fromJson(Map<String, dynamic> json) => NotificationLatest(
    id: (json['id'] as num).toInt(),
    className: json['class']?.toString() ?? '',
    app: json['app']?.toString(),
    message: json['message']?.toString() ?? '',
  );
}
