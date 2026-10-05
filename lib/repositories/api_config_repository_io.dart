import 'dart:io';

import 'api_config_preferences_repository.dart';
import 'api_config_repository.dart';
import 'api_config_sqlite_repository.dart';

ApiConfigRepository createApiConfigRepository() {
  if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
    return ApiConfigSqliteRepository.instance;
  }
  // SharedPreferences works on Windows and Linux; sqflite does not support
  // those desktop targets without additional FFI setup.
  return ApiConfigPreferencesRepository();
}
