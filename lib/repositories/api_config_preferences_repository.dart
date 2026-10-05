import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/api_config.dart';
import 'api_config_repository.dart';

class ApiConfigPreferencesRepository implements ApiConfigRepository {
  static const _configsKey = 'api_configs_json';
  static const _legacyUrlKey = 'api_url';
  static const _legacyTokenKey = 'api_token';
  static const _activeIdKey = 'active_api_config_id';

  Future<SharedPreferences> get _preferences => SharedPreferences.getInstance();

  @override
  Future<List<ApiConfig>> getAll() async {
    final preferences = await _preferences;
    final json = preferences.getString(_configsKey);
    if (json == null) return _migrateLegacy(preferences);
    final rows = jsonDecode(json) as List<dynamic>;
    return rows.map((row) => ApiConfig.fromMap(Map<String, Object?>.from(row as Map))).toList();
  }

  Future<List<ApiConfig>> _migrateLegacy(SharedPreferences preferences) async {
    final oldUrl = preferences.getString(_legacyUrlKey);
    if (oldUrl == null || oldUrl.isEmpty) return [];

    const legacyId = 1;
    final migrated = ApiConfig(
      id: legacyId,
      name: oldUrl,
      apiUrl: oldUrl,
      apiToken: preferences.getString(_legacyTokenKey) ?? '',
      isActive: true,
    );
    await _write(preferences, [migrated]);
    await preferences.setInt(_activeIdKey, legacyId);
    return [migrated];
  }

  @override
  Future<ApiConfig?> getActive() async {
    final configs = await getAll();
    if (configs.isEmpty) return null;
    final preferences = await _preferences;
    final preferredId = preferences.getInt(_activeIdKey);
    if (preferredId != null) {
      for (final config in configs) {
        if (config.id == preferredId && config.isActive) return config;
      }
    }
    for (final config in configs) {
      if (config.isActive) return config;
    }
    return null;
  }

  @override
  Future<ApiConfig?> getById(int id) async {
    for (final config in await getAll()) {
      if (config.id == id) return config;
    }
    return null;
  }

  @override
  Future<ApiConfig> load() async => await getActive() ?? ApiConfig.defaults;

  @override
  Future<int> create(ApiConfig config) async {
    final preferences = await _preferences;
    final configs = await getAll();
    final maxId = configs.fold<int>(0, (maxId, item) => item.id != null && item.id! > maxId ? item.id! : maxId);
    final created = ApiConfig(
      id: maxId + 1,
      name: config.name,
      apiUrl: config.apiUrl,
      apiToken: config.apiToken,
      isActive: configs.isEmpty,
    );
    configs.add(created);
    await _write(preferences, configs);
    if (created.isActive) await preferences.setInt(_activeIdKey, created.id!);
    return created.id!;
  }

  @override
  Future<void> update(ApiConfig config) async {
    final id = config.id;
    if (id == null) throw ArgumentError('Config ID is required to update');
    final preferences = await _preferences;
    final configs = await getAll();
    final index = configs.indexWhere((item) => item.id == id);
    if (index == -1) throw StateError('API configuration not found');
    configs[index] = config;
    await _write(preferences, configs);
  }

  @override
  Future<void> delete(int id) async {
    final preferences = await _preferences;
    final configs = await getAll();
    final index = configs.indexWhere((item) => item.id == id);
    if (index == -1) return;
    configs.removeAt(index);
    await _write(preferences, configs);
    await _syncPreferredActive(preferences, configs);
  }

  @override
  Future<void> setActive(int id) async {
    final preferences = await _preferences;
    final configs = await getAll();
    if (!configs.any((config) => config.id == id)) {
      throw StateError('API configuration not found');
    }
    await _write(preferences, configs.map((config) => config.id == id ? _withActive(config, true) : config).toList());
    await preferences.setInt(_activeIdKey, id);
  }

  @override
  Future<void> setInactive(int id) async {
    final preferences = await _preferences;
    final configs = await getAll();
    final index = configs.indexWhere((config) => config.id == id);
    if (index == -1) throw StateError('API configuration not found');
    configs[index] = _withActive(configs[index], false);
    await _write(preferences, configs);
    await _syncPreferredActive(preferences, configs);
  }

  Future<void> _syncPreferredActive(SharedPreferences preferences, List<ApiConfig> configs) async {
    final activeConfigs = configs.where((config) => config.isActive).toList();
    if (activeConfigs.isEmpty) {
      await preferences.remove(_activeIdKey);
      return;
    }
    final preferredId = preferences.getInt(_activeIdKey);
    if (!activeConfigs.any((config) => config.id == preferredId)) {
      final activeId = activeConfigs.first.id;
      if (activeId == null) {
        await preferences.remove(_activeIdKey);
      } else {
        await preferences.setInt(_activeIdKey, activeId);
      }
    }
  }

  ApiConfig _withActive(ApiConfig config, bool isActive) =>
      ApiConfig(id: config.id, name: config.name, apiUrl: config.apiUrl, apiToken: config.apiToken, isActive: isActive);

  Future<void> _write(SharedPreferences preferences, List<ApiConfig> configs) async {
    await preferences.setString(_configsKey, jsonEncode(configs.map((config) => config.toMap()).toList()));
  }
}
