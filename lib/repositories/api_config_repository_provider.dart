import 'api_config_repository.dart';
import 'api_config_repository_stub.dart'
    if (dart.library.io) 'api_config_repository_io.dart'
    if (dart.library.js_interop) 'api_config_repository_web.dart'
    if (dart.library.html) 'api_config_repository_web.dart'
    as platform;

final ApiConfigRepository apiConfigRepository = platform
    .createApiConfigRepository();
