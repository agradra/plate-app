import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../models/daily_record.dart';
import '../models/diet_settings.dart';
import '../models/meal_entry.dart';
import 'app_services.dart';
import 'database_service.dart';

/// 식단 기록(`meal_entries`) 및 날짜별 설정 스냅샷(`daily_records`) SQLite 저장소
class DietRepository {
  const DietRepository({this.databaseService});

  final DatabaseService? databaseService;

  DatabaseService? get _resolvedDb {
    if (databaseService != null) return databaseService;
    return AppServices.isInitialized ? AppServices.instance.database : null;
  }

  Future<void> insertMeal({
    required MealEntry entry,
    required DietSettings currentSettings,
  }) async {
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.transaction((txn) async {
        await dbService.ensureDailySnapshot(
          entry.date,
          currentSettings,
          executor: txn,
        );
        await txn.insert(
          'meal_entries',
          entry.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      });
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  /// 여러 식단 항목을 단일 트랜잭션으로 일괄 저장
  Future<void> insertMeals({
    required List<MealEntry> entries,
    required DietSettings currentSettings,
  }) async {
    if (entries.isEmpty) return;
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.transaction((txn) async {
        final ensuredDates = <String>{};
        for (final entry in entries) {
          if (ensuredDates.add(entry.date)) {
            await dbService.ensureDailySnapshot(
              entry.date,
              currentSettings,
              executor: txn,
            );
          }
        }
        final batch = txn.batch();
        for (final entry in entries) {
          batch.insert(
            'meal_entries',
            entry.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      });
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  /// 해당 날짜의 스냅샷이 이미 저장돼 있는 경우에만 최신 설정으로 갱신
  Future<bool> updateDailySnapshotIfExists({
    required String date,
    required DietSettings settings,
  }) async {
    final dbService = _resolvedDb;
    if (dbService == null) return false;

    try {
      return await dbService.updateDailySnapshotIfExists(date, settings);
    } on MissingPluginException {
      return false;
    }
  }

  Future<DailyRecord> loadDailyRecord({
    required String date,
    required DietSettings fallbackSettings,
  }) async {
    final dbService = _resolvedDb;
    if (dbService == null) {
      return DailyRecord(
        date: date,
        settingsSnapshot: fallbackSettings,
        entries: const [],
        fromDatabase: false,
      );
    }

    try {
      final db = await dbService.database;
      return await db.transaction((txn) async {
        final snapshotRows = await txn.query(
          'daily_records',
          columns: ['settings_json'],
          where: 'date = ?',
          whereArgs: [date],
          limit: 1,
        );
        final persistedSnapshot = snapshotRows.isEmpty
            ? null
            : DietSettings.tryParseJson(
                snapshotRows.first['settings_json'] as String?,
              );
        final snapshot = persistedSnapshot ?? fallbackSettings;
        final rows = await txn.query(
          'meal_entries',
          where: 'date = ?',
          whereArgs: [date],
          orderBy: 'logged_at DESC',
        );
        return DailyRecord(
          date: date,
          settingsSnapshot: snapshot,
          entries: rows.map(MealEntry.fromMap).toList(),
          fromDatabase: true,
          hasPersistedSnapshot: persistedSnapshot != null,
        );
      });
    } on MissingPluginException {
      return DailyRecord(
        date: date,
        settingsSnapshot: fallbackSettings,
        entries: const [],
        fromDatabase: false,
      );
    }
  }

  /// 지정 기간(`startDate` ~ `endDate`, `YYYY-MM-DD`, 생략 시 전체)의 날짜별 총 칼로리 및 설정 스냅샷 집계
  Future<Map<String, DailyCalorieSummary>?> loadDailyCalorieSummaries({
    String? startDate,
    String? endDate,
    required DietSettings fallbackSettings,
  }) async {
    final dbService = _resolvedDb;
    if (dbService == null) return null;

    try {
      final db = await dbService.database;
      final clauses = <String>[];
      final whereArgs = <Object>[];
      if (startDate != null) {
        clauses.add('date >= ?');
        whereArgs.add(startDate);
      }
      if (endDate != null) {
        clauses.add('date <= ?');
        whereArgs.add(endDate);
      }
      final whereClause = clauses.isEmpty ? null : clauses.join(' AND ');

      final snapshotsByDate = <String, DietSettings>{};
      final result = <String, DailyCalorieSummary>{};

      await db.transaction((txn) async {
        final snapshotRows = await txn.query(
          'daily_records',
          columns: ['date', 'settings_json'],
          where: whereClause,
          whereArgs: whereArgs.isEmpty ? null : whereArgs,
        );

        for (final row in snapshotRows) {
          final date = row['date'] as String?;
          final rawJson = row['settings_json'] as String?;
          if (date == null) continue;
          final parsed = DietSettings.tryParseJson(rawJson);
          if (parsed != null) {
            snapshotsByDate[date] = parsed;
          }
        }

        final mealSqlWhere = whereClause == null ? '' : 'WHERE $whereClause';
        final mealRows = await txn.rawQuery(
          '''
          SELECT date, SUM(calories) AS total_calories, COUNT(*) AS meal_count
          FROM meal_entries
          $mealSqlWhere
          GROUP BY date
          ''',
          whereArgs,
        );

        for (final row in mealRows) {
          final date = row['date'] as String?;
          if (date == null) continue;
          final totalCal = (row['total_calories'] as num?)?.toDouble() ?? 0.0;
          final count = (row['meal_count'] as num?)?.toInt() ?? 0;
          result[date] = DailyCalorieSummary(
            date: date,
            totalCalories: totalCal,
            mealCount: count,
            settingsSnapshot: snapshotsByDate[date] ?? fallbackSettings,
          );
        }
      });

      for (final entry in snapshotsByDate.entries) {
        result.putIfAbsent(
          entry.key,
          () => DailyCalorieSummary(
            date: entry.key,
            totalCalories: 0.0,
            mealCount: 0,
            settingsSnapshot: entry.value,
          ),
        );
      }

      return result;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> deleteMeal(String id) async {
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.delete(
        'meal_entries',
        where: 'id = ?',
        whereArgs: [id],
      );
    } on MissingPluginException {
      // 테스트 환경 폴백
    }
  }
}
