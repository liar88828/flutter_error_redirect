import 'api_config_preferences_repository.dart';
import 'api_config_repository.dart';

ApiConfigRepository createApiConfigRepository() =>
    ApiConfigPreferencesRepository();
