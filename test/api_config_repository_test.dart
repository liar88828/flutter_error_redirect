import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_error_redirect/models/api_config.dart';
import 'package:flutter_error_redirect/repositories/api_config_preferences_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ApiConfigPreferencesRepository repository;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = ApiConfigPreferencesRepository();
  });

  test('creates multiple configurations without replacing existing ones', () async {
    final firstId = await repository.create(
      const ApiConfig(name: 'Production', apiUrl: 'https://prod.example/api', apiToken: 'prod-token'),
    );
    final secondId = await repository.create(
      const ApiConfig(name: 'Staging', apiUrl: 'https://stage.example/api', apiToken: 'stage-token'),
    );

    final configs = await repository.getAll();
    expect(configs, hasLength(2));
    expect(configs.map((config) => config.name), containsAll(['Production', 'Staging']));
    expect((await repository.getActive())?.id, firstId);
    expect(secondId, isNot(firstId));
  });

  test('updates, activates, and deletes a configuration', () async {
    final id = await repository.create(
      const ApiConfig(name: 'Local', apiUrl: 'http://localhost/api', apiToken: 'old-token'),
    );
    await repository.update(
      ApiConfig(id: id, name: 'Local dev', apiUrl: 'http://localhost:8080/api', apiToken: 'new-token', isActive: true),
    );
    final updated = (await repository.getAll()).single;
    expect(updated.name, 'Local dev');
    expect(updated.apiUrl, 'http://localhost:8080/api');
    expect(updated.apiToken, 'new-token');

    final secondId = await repository.create(
      const ApiConfig(name: 'Test', apiUrl: 'https://test.example/api', apiToken: 'test-token'),
    );
    await repository.setActive(secondId);
    expect((await repository.getActive())?.id, secondId);
    expect(
      (await repository.getAll()).where((config) => config.isActive).map((config) => config.id),
      containsAll([id, secondId]),
    );

    await repository.delete(secondId);
    expect((await repository.getActive())?.id, id);
    final remainingConfigs = await repository.getAll();
    expect(remainingConfigs, hasLength(1));
    expect(remainingConfigs.single.isActive, isTrue);
  });

  test('activates and deactivates configurations independently', () async {
    final firstId = await repository.create(
      const ApiConfig(name: 'Production', apiUrl: 'https://prod.example/api', apiToken: 'prod-token'),
    );
    final secondId = await repository.create(
      const ApiConfig(name: 'Staging', apiUrl: 'https://stage.example/api', apiToken: 'stage-token'),
    );

    await repository.setActive(secondId);
    expect((await repository.getAll()).where((config) => config.isActive), hasLength(2));

    await repository.setInactive(firstId);
    expect((await repository.getAll()).where((config) => config.isActive).map((config) => config.id), [secondId]);

    await repository.setInactive(secondId);
    expect(await repository.getActive(), isNull);
    expect((await repository.getAll()).every((config) => !config.isActive), isTrue);
  });
}
