import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/diet_settings.dart';
import 'app_logger.dart';

/// 모바일 SQLite(`sqflite`) 데이터베이스 연결, 날짜별 설정 스냅샷 및 식단 기록 관리 서비스
class DatabaseService {
  static const String dbName = 'plate.db';
  static const int dbVersion = 5;

  Database? _database;
  Future<Database>? _opening;

  /// 첫 쿼리 시점에 지연 초기화하여 앱 시작 지연을 방지합니다.
  /// 동시 호출 시 단일 초기화 Future를 공유해 중복 오픈 레이스를 방지합니다.
  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }
    final inFlight = _opening;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _openDatabase();
    _opening = future;
    try {
      final db = await future;
      _database = db;
      return db;
    } finally {
      if (identical(_opening, future)) {
        _opening = null;
      }
    }
  }

  Future<Database> _openDatabase() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, dbName);

    return openDatabase(
      dbPath,
      version: dbVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE daily_records (
        date TEXT PRIMARY KEY,
        settings_json TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE meal_entries (
        id TEXT PRIMARY KEY,
        date TEXT NOT NULL,
        name TEXT NOT NULL,
        calories REAL NOT NULL,
        carbs REAL NOT NULL DEFAULT 0,
        sugar REAL NOT NULL DEFAULT 0,
        protein REAL NOT NULL DEFAULT 0,
        fat REAL NOT NULL DEFAULT 0,
        saturated_fat REAL NOT NULL DEFAULT 0,
        trans_fat REAL NOT NULL DEFAULT 0,
        sodium REAL NOT NULL DEFAULT 0,
        cholesterol REAL NOT NULL DEFAULT 0,
        memo TEXT,
        logged_at INTEGER NOT NULL,
        FOREIGN KEY(date) REFERENCES daily_records(date) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_meal_entries_date ON meal_entries(date)',
    );

    await _createFavoriteMealsTable(db);
    await _createFavoriteFoldersTable(db);
  }

  Future<void> _createFavoriteMealsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS favorite_meals (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        calories REAL NOT NULL,
        carbs REAL NOT NULL DEFAULT 0,
        sugar REAL NOT NULL DEFAULT 0,
        protein REAL NOT NULL DEFAULT 0,
        fat REAL NOT NULL DEFAULT 0,
        saturated_fat REAL NOT NULL DEFAULT 0,
        trans_fat REAL NOT NULL DEFAULT 0,
        sodium REAL NOT NULL DEFAULT 0,
        cholesterol REAL NOT NULL DEFAULT 0,
        memo TEXT,
        folder_id TEXT,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createFavoriteFoldersTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS favorite_folders (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createFavoriteMealsTable(db);
    }
    if (oldVersion < 3) {
      await _createFavoriteFoldersTable(db);
      final cols = await db.rawQuery('PRAGMA table_info(favorite_meals)');
      final hasFolderId = cols.any((c) => c['name'] == 'folder_id');
      if (!hasFolderId) {
        await db.execute('ALTER TABLE favorite_meals ADD COLUMN folder_id TEXT');
      }
    }
    if (oldVersion < 4) {
      final cols = await db.rawQuery('PRAGMA table_info(favorite_meals)');
      final hasSortOrder = cols.any((c) => c['name'] == 'sort_order');
      if (!hasSortOrder) {
        await db.execute(
          'ALTER TABLE favorite_meals ADD COLUMN sort_order INTEGER NOT NULL DEFAULT 0',
        );
      }
    }
    if (oldVersion < 5) {
      final cols = await db.rawQuery('PRAGMA table_info(favorite_folders)');
      final hasSortOrder = cols.any((c) => c['name'] == 'sort_order');
      if (!hasSortOrder) {
        await db.execute(
          'ALTER TABLE favorite_folders ADD COLUMN sort_order INTEGER NOT NULL DEFAULT 0',
        );
      }
    }
  }

  /// 해당 날짜에 저장된 설정 스냅샷이 없으면 현재 설정을 박제하여 저장하고,
  /// 이미 스냅샷이 존재하면 과거 설정을 그대로 유지해 반환합니다.
  Future<DietSettings> ensureDailySnapshot(
    String date,
    DietSettings currentSettings,
  ) async {
    final existing = await getDailySnapshot(date);
    if (existing != null) return existing;

    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert(
      'daily_records',
      {
        'date': date,
        'settings_json': jsonEncode(currentSettings.toJson()),
        'created_at': now,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return (await getDailySnapshot(date)) ?? currentSettings;
  }

  /// 해당 날짜의 스냅샷 행이 이미 존재하는 경우에만 설정 JSON과 수정 시각을 갱신합니다.
  /// (기록이 없는 날짜에 빈 `daily_records` 행을 새로 만들지 않음)
  Future<bool> updateDailySnapshotIfExists(
    String date,
    DietSettings settings,
  ) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final updated = await db.update(
      'daily_records',
      {
        'settings_json': jsonEncode(settings.toJson()),
        'updated_at': now,
      },
      where: 'date = ?',
      whereArgs: [date],
    );
    return updated > 0;
  }

  Future<DietSettings?> getDailySnapshot(String date) async {
    final db = await database;
    final rows = await db.query(
      'daily_records',
      columns: ['settings_json'],
      where: 'date = ?',
      whereArgs: [date],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final raw = rows.first['settings_json'] as String;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        AppLogger.warning('daily_records($date) settings_json 형식이 올바르지 않습니다');
        return null;
      }
      return DietSettings.fromJson(decoded);
    } catch (e) {
      AppLogger.warning('daily_records($date) settings_json 파싱 실패: $e');
      return null;
    }
  }

  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
    }
    _database = null;
  }
}
