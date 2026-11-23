import 'dart:convert';

class ErrorLog {
  const ErrorLog({
    required this.id,
    required this.app,
    required this.className,
    required this.message,
    required this.file,
    required this.line,
    this.deduplicationKey,
    required this.trace,
    required this.url,
    required this.method,
    required this.userId,
    required this.ip,
    required this.count,
    required this.context,
    this.resolvedAt,
    required this.createdAt,
    required this.updatedAt,
    required this.user,
  });

  final int id;
  final String? app;
  final String className;
  final String message;
  final String file;
  final int line;
  final String? deduplicationKey;
  final String trace;
  final String? url;
  final String? method;
  final int? userId;
  final String? ip;
  final int count;
  final Map<String, dynamic>? context;
  final String? resolvedAt;
  final String createdAt;
  final String updatedAt;
  final ErrorLogUser? user;

  factory ErrorLog.fromJson(Map<String, dynamic> json) => ErrorLog(
    id: _requiredInt(json, 'id'),
    app: _optionalString(json['app']),
    className: _readString(json['class'], fallback: 'Unknown error'),
    message: _readString(json['message']),
    file: _readString(json['file'], fallback: 'Unknown file'),
    line: _requiredInt(json, 'line'),
    deduplicationKey: _optionalString(json['deduplication_key']),
    trace: _readString(json['trace']),
    url: _optionalString(json['url']),
    method: _optionalString(json['method']),
    userId: json['user_id'] as int?,
    ip: _optionalString(json['ip']),
    count: _requiredInt(json, 'count'),
    context: _readContext(json['context']),
    resolvedAt: _optionalString(json['resolved_at']),
    createdAt: _readString(json['created_at']),
    updatedAt: _readString(json['updated_at']),
    user: _readUser(json['user']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'app': app,
    'class': className,
    'message': message,
    'file': file,
    'line': line,
    if (deduplicationKey != null) 'deduplication_key': deduplicationKey,
    'trace': trace,
    'url': url,
    'method': method,
    'user_id': userId,
    'ip': ip,
    'count': count,
    'context': context,
    if (resolvedAt != null) 'resolved_at': resolvedAt,
    'created_at': createdAt,
    'updated_at': updatedAt,
    'user': user?.toJson(),
  };

  static int _requiredInt(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is int) return value;
    throw FormatException('Expected "$key" to be an integer.');
  }

  static String _readString(Object? value, {String fallback = ''}) => value == null ? fallback : value.toString();

  static String? _optionalString(Object? value) => value?.toString();

  static Map<String, dynamic>? _readContext(Object? value) {
    if (value == null) return null;
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is String) {
      if (value.trim().isEmpty) return null;
      try {
        final decoded = jsonDecode(value);
        if (decoded == null) return null;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
        return {'value': decoded};
      } on FormatException {
        return {'value': value};
      }
    }
    return {'value': value};
  }

  static ErrorLogUser? _readUser(Object? value) {
    if (value == null) return null;
    if (value is Map) return ErrorLogUser.fromJson(Map<String, dynamic>.from(value));
    throw const FormatException('Expected "user" to be an object or null.');
  }
}

class ErrorLogUser {
  const ErrorLogUser({required this.id, required this.name});

  final int id;
  final String name;

  factory ErrorLogUser.fromJson(Map<String, dynamic> json) => ErrorLogUser(
    id: ErrorLog._requiredInt(json, 'id'),
    name: ErrorLog._readString(json['name'], fallback: 'Unknown user'),
  );

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}
