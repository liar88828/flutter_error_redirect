class ApiConfig {
  const ApiConfig({
    this.id,
    required this.name,
    required this.apiUrl,
    required this.apiToken,
    this.isActive = false,
  });

  static const defaults = ApiConfig(
    name: 'Default',
    apiUrl: 'https://your-domain.com/api',
    apiToken: '',
  );

  final int? id;
  final String name;
  final String apiUrl;
  final String apiToken;
  final bool isActive;

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'name': name,
    'api_url': apiUrl,
    'api_token': apiToken,
    'is_active': isActive,
  };

  factory ApiConfig.fromMap(Map<String, Object?> map) => ApiConfig(
    id: map['id'] as int?,
    name: map['name'] as String? ?? (map['api_url'] as String),
    apiUrl: map['api_url'] as String,
    apiToken: map['api_token'] as String,
    isActive: map['is_active'] == true || map['is_active'] == 1,
  );
}
