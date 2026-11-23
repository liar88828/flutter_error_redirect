import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/fcm_message_record.dart';

class FcmMessageRepository {
  FcmMessageRepository._();

  static final FcmMessageRepository instance = FcmMessageRepository._();

  static const _databaseName = 'fcm_messages.db';
  static const _tableName = 'fcm_messages';
  static const _prefsKey = 'fcm_messages_json';

  Database? _database;

  Future<Database> get _db async {
    if (_database != null) {
      return _database!;
    }

    final databasePath = await getDatabasesPath();
    _database = await openDatabase(
      path.join(databasePath, _databaseName),
      version: 1,
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE IF NOT EXISTS $_tableName (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            message_id TEXT,
            title TEXT NOT NULL,
            body TEXT NOT NULL,
            data_json TEXT NOT NULL,
            received_at TEXT NOT NULL
          )
        ''');
      },
    );
    return _database!;
  }

  Future<FcmMessageRecord> insert(FcmMessageRecord record) async {
    if (kIsWeb) {
      return _insertPrefs(record);
    }

    try {
      final db = await _db;
      final id = await db.insert(_tableName, record.toMap());
      return record.copyWith(id: id);
    } catch (_) {
      return _insertPrefs(record);
    }
  }

  Future<List<FcmMessageRecord>> getAll() async {
    if (kIsWeb) {
      return _getAllPrefs();
    }

    try {
      final db = await _db;
      final rows = await db.query(_tableName, orderBy: 'id DESC');
      return rows.map(FcmMessageRecord.fromMap).toList();
    } catch (_) {
      return _getAllPrefs();
    }
  }

  Future<void> deleteByTitle(String title) async {
    if (kIsWeb) {
      await _deleteByTitlePrefs(title);
      return;
    }

    try {
      final db = await _db;
      await db.delete(_tableName, where: 'title = ?', whereArgs: [title]);
    } catch (_) {
      await _deleteByTitlePrefs(title);
    }
  }

  Future<void> deleteByIds(List<int> ids) async {
    if (ids.isEmpty) return;

    if (kIsWeb) {
      await _deleteByIdsPrefs(ids);
      return;
    }

    try {
      final db = await _db;
      final placeholders = List<String>.filled(ids.length, '?').join(', ');
      await db.delete(_tableName, where: 'id IN ($placeholders)', whereArgs: ids);
    } catch (_) {
      await _deleteByIdsPrefs(ids);
    }
  }

  Future<void> clear() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
      return;
    }

    try {
      final db = await _db;
      await db.delete(_tableName);
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    }
  }

  Future<FcmMessageRecord> _insertPrefs(FcmMessageRecord record) async {
    final existing = await _getAllPrefs();
    final nextId = existing.isEmpty
        ? 1
        : existing.map((e) => e.id ?? 0).reduce((a, b) => a > b ? a : b) + 1;
    final saved = record.copyWith(id: nextId);
    final updated = <FcmMessageRecord>[saved, ...existing];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(updated.map((e) => e.toMap()).toList()));
    return saved;
  }

  Future<List<FcmMessageRecord>> _getAllPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      return <FcmMessageRecord>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <FcmMessageRecord>[];
      return decoded
          .whereType<Map<dynamic, dynamic>>()
          .map((item) => FcmMessageRecord.fromMap(Map<String, Object?>.from(item)))
          .toList();
    } catch (_) {
      return <FcmMessageRecord>[];
    }
  }

  Future<void> _deleteByTitlePrefs(String title) async {
    final existing = await _getAllPrefs();
    final remaining = existing.where((e) => e.title != title).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(remaining.map((e) => e.toMap()).toList()));
  }

  Future<void> _deleteByIdsPrefs(List<int> ids) async {
    final idSet = ids.toSet();
    final existing = await _getAllPrefs();
    final remaining = existing.where((e) => e.id == null || !idSet.contains(e.id)).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(remaining.map((e) => e.toMap()).toList()));
  }
}
