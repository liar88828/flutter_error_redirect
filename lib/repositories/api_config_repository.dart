import '../models/api_config.dart';

abstract interface class ApiConfigRepository {
  Future<List<ApiConfig>> getAll();
  Future<ApiConfig?> getById(int id);
  Future<ApiConfig?> getActive();
  Future<ApiConfig> load();
  Future<int> create(ApiConfig config);
  Future<void> update(ApiConfig config);
  Future<void> delete(int id);

  /// Enables this configuration without disabling other active configurations.
  Future<void> setActive(int id);
  Future<void> setInactive(int id);
}
