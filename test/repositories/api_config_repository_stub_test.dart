import 'package:flutter_error_redirect/repositories/api_config_repository_stub.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('createApiConfigRepository throws UnsupportedError on stub', () {
    expect(createApiConfigRepository, throwsUnsupportedError);
  });
}
