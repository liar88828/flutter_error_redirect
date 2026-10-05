import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/api_config.dart';
import 'api_config_repository.dart';

class ApiConfigSqliteRepository implements ApiConfigRepository {
  ApiConfigSqliteRepository._();

  static final instance = ApiConfigSqliteRepository._();
  static const _databaseName = 'error_redirect.db';
  static const _tableName = 'api_configs';

  Future<Database>? _database;

  Future<Database> get _db => _database ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final databasePath = await getDatabasesPath();
    return openDatabase(
      path.join(databasePath, _databaseName),
      version: 3,
      onCreate: (database, version) => _createTable(database),
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 3) await _upgrade(database);
      },
    );
  }

  Future<void> _createTable(DatabaseExecutor database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS $_tableName (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        api_url TEXT NOT NULL,
        api_token TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> _upgrade(Database database) async {
    await _createTable(database);
    final legacyExists = await database.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'api_config'",
    );
    if (legacyExists.isEmpty) return;

    final rows = await database.query('api_config', limit: 1);
    if (rows.isNotEmpty) {
      final old = rows.first;
      final url = old['api_url'] as String;
      await database.insert(_tableName, {'name': url, 'api_url': url, 'api_token': old['api_token'], 'is_active': 1});
    }
    await database.execute('DROP TABLE api_config');
  }

  @override
  Future<List<ApiConfig>> getAll() async {
    final rows = await (await _db).query(_tableName, orderBy: 'id DESC');
    return rows.map((row) => ApiConfig.fromMap(row)).toList();
  }

  @override
  Future<ApiConfig?> getActive() async {
    final rows = await (await _db).query(_tableName, where: 'is_active = 1', orderBy: 'id DESC', limit: 1);
    if (rows.isEmpty) return null;
    return ApiConfig.fromMap(rows.first);
  }

  @override
  Future<ApiConfig?> getById(int id) async {
    final rows = await (await _db).query(_tableName, where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return ApiConfig.fromMap(rows.first);
  }

  @override
  Future<ApiConfig> load() async => await getActive() ?? ApiConfig.defaults;

  @override
  Future<int> create(ApiConfig config) async {
    final database = await _db;
    return database.transaction((transaction) async {
      final count = Sqflite.firstIntValue(await transaction.rawQuery('SELECT COUNT(*) FROM $_tableName')) ?? 0;
      final id = await transaction.insert(_tableName, {
        'name': config.name,
        'api_url': config.apiUrl,
        'api_token': config.apiToken,
        'is_active': count == 0 ? 1 : 0,
      });
      return id;
    });
  }

  @override
  Future<void> update(ApiConfig config) async {
    final id = config.id;
    if (id == null) throw ArgumentError('Config ID is required to update');
    final database = await _db;
    final count = await database.update(
      _tableName,
      {'name': config.name, 'api_url': config.apiUrl, 'api_token': config.apiToken},
      where: 'id = ?',
      whereArgs: [id],
    );
    if (count == 0) throw StateError('API configuration not found');
  }

  @override
  Future<void> delete(int id) async {
    final database = await _db;
    await database.delete(_tableName, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> setActive(int id) async {
    final database = await _db;
    await database.transaction((transaction) async {
      final found = await transaction.query(_tableName, columns: ['id'], where: 'id = ?', whereArgs: [id], limit: 1);
      if (found.isEmpty) throw StateError('API configuration not found');
      await transaction.update(_tableName, {'is_active': 1}, where: 'id = ?', whereArgs: [id]);
    });
  }

  @override
  Future<void> setInactive(int id) async {
    final updated = await (await _db).update(_tableName, {'is_active': 0}, where: 'id = ?', whereArgs: [id]);
    if (updated == 0) throw StateError('API configuration not found');
  }
}
