import 'package:flutter_error_redirect/repositories/api_config_preferences_repository.dart';
import 'package:flutter_error_redirect/repositories/api_config_repository_web.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('createApiConfigRepository returns ApiConfigPreferencesRepository on web', () {
    expect(createApiConfigRepository(), isA<ApiConfigPreferencesRepository>());
  });
}
