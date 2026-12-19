import 'package:flutter_error_redirect/models/api_config.dart';
import 'package:flutter_error_redirect/repositories/api_config_preferences_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  test('getAll is empty and load falls back to ApiConfig.defaults', () async {
    expect(await repository.getAll(), isEmpty);
    expect(await repository.getActive(), isNull);

    final loaded = await repository.load();
    expect(loaded.apiUrl, ApiConfig.defaults.apiUrl);
  });

  test('migrates legacy api_url / api_token keys into an active config', () async {
    SharedPreferences.setMockInitialValues({
      'api_url': 'https://legacy.example/api',
      'api_token': 'legacy-token',
    });

    final configs = await repository.getAll();

    expect(configs, hasLength(1));
    expect(configs.single.id, 1);
    expect(configs.single.apiUrl, 'https://legacy.example/api');
    expect(configs.single.apiToken, 'legacy-token');
    expect(configs.single.isActive, isTrue);
    expect((await repository.getActive())?.id, 1);
  });

  test('getById returns the matching config or null', () async {
    final id = await repository.create(
      const ApiConfig(name: 'Prod', apiUrl: 'https://prod.example/api', apiToken: 't'),
    );

    expect((await repository.getById(id))?.name, 'Prod');
    expect(await repository.getById(999), isNull);
  });

  test('update requires an id and an existing config', () async {
    expect(
      () => repository.update(const ApiConfig(name: 'x', apiUrl: 'u', apiToken: 't')),
      throwsArgumentError,
    );
    expect(
      () => repository.update(const ApiConfig(id: 42, name: 'x', apiUrl: 'u', apiToken: 't')),
      throwsStateError,
    );
  });

  test('setActive / setInactive throw for unknown ids and delete ignores them', () async {
    expect(() => repository.setActive(7), throwsStateError);
    expect(() => repository.setInactive(7), throwsStateError);
    await repository.delete(7);
    expect(await repository.getAll(), isEmpty);
  });

  test('only the first created config is active and ids keep incrementing', () async {
    final first = await repository.create(const ApiConfig(name: 'A', apiUrl: 'a', apiToken: 't'));
    final second = await repository.create(const ApiConfig(name: 'B', apiUrl: 'b', apiToken: 't'));
    await repository.delete(first);
    final third = await repository.create(const ApiConfig(name: 'C', apiUrl: 'c', apiToken: 't'));

    expect(second, first + 1);
    expect(third, second + 1);
    final all = await repository.getAll();
    expect(all.map((c) => c.name), ['B', 'C']);
  });

  test('load returns the active config when one exists', () async {
    await repository.create(const ApiConfig(name: 'Prod', apiUrl: 'https://prod.example/api', apiToken: 'secret'));

    final loaded = await repository.load();

    expect(loaded.name, 'Prod');
    expect(loaded.apiToken, 'secret');
  });
}
