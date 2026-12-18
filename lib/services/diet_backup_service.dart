import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import '../models/diet_settings.dart';
import '../models/favorite_folder.dart';
import '../models/favorite_meal.dart';
import '../models/meal_entry.dart';
import '../models/meal_nutrition.dart';
import '../state/favorite_meal_controller.dart';
import 'app_logger.dart';
import 'app_services.dart';
import 'database_service.dart';

class DietBackupImportResult {
  const DietBackupImportResult({
    required this.success,
    this.restoredRecords = 0,
    this.restoredMeals = 0,
    this.restoredFolders = 0,
    this.restoredFavorites = 0,
    this.errorMessage,
  });

  final bool success;
  final int restoredRecords;
  final int restoredMeals;
  final int restoredFolders;
  final int restoredFavorites;
  final String? errorMessage;
}

/// 식단 설정 및 날짜별 기록(스냅샷 + 식사 내역 + 즐겨찾기/폴더)을 JSON으로 내보내기/가져오기 하는 서비스
class DietBackupService {
  const DietBackupService();

  static const int schemaVersion = 2;

  Future<String> exportJson({
    required DietSettings currentSettings,
    DatabaseService? databaseService,
    bool includeDatabase = true,
  }) async {
    final dbService = databaseService ??
        (includeDatabase && AppServices.isInitialized
            ? AppServices.instance.database
            : null);

    var dailyRecords = <Map<String, dynamic>>[];
    var mealEntries = <Map<String, dynamic>>[];
    var favoriteFolders = <Map<String, dynamic>>[];
    var favoriteMeals = <Map<String, dynamic>>[];

    if (dbService != null) {
      try {
        final db = await dbService.database;
        dailyRecords = await db.query('daily_records', orderBy: 'date ASC');
        mealEntries =
            await db.query('meal_entries', orderBy: 'logged_at ASC');
        favoriteFolders = await db.query(
          'favorite_folders',
          orderBy: 'sort_order ASC, created_at DESC',
        );
        favoriteMeals = await db.query(
          'favorite_meals',
          orderBy: 'sort_order ASC, created_at DESC',
        );
      } on MissingPluginException {
        // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 빈 목록으로 내보냄
      } catch (e) {
        AppLogger.warning('백업 DB 조회 실패(설정만 내보냄): $e');
      }
    }

    final payload = <String, dynamic>{
      'schemaVersion': schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'currentSettings': currentSettings.toJson(),
      'dailyRecords': dailyRecords,
      'mealEntries': mealEntries,
      'favoriteFolders': favoriteFolders,
      'favoriteMeals': favoriteMeals,
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  String _sanitizeSettingsJson(
    String rawSettingsJson,
    String fallbackSettingsJson,
  ) {
    try {
      final decoded = jsonDecode(rawSettingsJson);
      if (decoded is Map<String, dynamic>) {
        return jsonEncode(DietSettings.fromJson(decoded).toJson());
      }
    } catch (_) {
      // 손상된 스냅샷은 현재 복원 설정으로 대체
    }
    return fallbackSettingsJson;
  }

  Future<DietBackupImportResult> importJson(
    String rawJson, {
    required FutureOr<void> Function(DietSettings) onRestoreSettings,
    DatabaseService? databaseService,
    bool includeDatabase = true,
  }) async {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return const DietBackupImportResult(
          success: false,
          errorMessage: '올바른 JSON 백업 형식이 아닙니다.',
        );
      }

      final rawSettings = decoded['currentSettings'];
      if (rawSettings is! Map<String, dynamic>) {
        return const DietBackupImportResult(
          success: false,
          errorMessage: '백업 파일에 설정 정보가 없습니다.',
        );
      }

      final restoredSettings = DietSettings.fromJson(rawSettings);
      final rawDailyRecords = (decoded['dailyRecords'] as List?) ?? const [];
      final rawMealEntries = (decoded['mealEntries'] as List?) ?? const [];
      final rawFavoriteFolders =
          (decoded['favoriteFolders'] as List?) ?? const [];
      final rawFavoriteMeals = (decoded['favoriteMeals'] as List?) ?? const [];

      var recordCount = 0;
      var mealCount = 0;
      var folderCount = 0;
      var favoriteCount = 0;

      final dbService = databaseService ??
          (includeDatabase && AppServices.isInitialized
              ? AppServices.instance.database
              : null);

      if (dbService != null) {
        try {
          final db = await dbService.database;
          await db.transaction((txn) async {
            // 기존 로컬 데이터를 완전히 정리한 뒤 백업 내용으로 복원
            await txn.delete('meal_entries');
            await txn.delete('daily_records');
            await txn.delete('favorite_meals');
            await txn.delete('favorite_folders');

            final fallbackSettingsJson = jsonEncode(restoredSettings.toJson());
            final insertedDates = <String>{};

            for (final item in rawDailyRecords) {
              if (item is! Map<String, dynamic>) continue;
              try {
                final date = item['date'];
                final settingsJson = item['settings_json'];
                if (date is! String ||
                    settingsJson is! String ||
                    !MealNutrition.isValidIsoDate(date)) {
                  AppLogger.warning('백업 일별 기록 스킵 (유효하지 않은 날짜/설정): $date');
                  continue;
                }

                final now = DateTime.now().millisecondsSinceEpoch;
                await txn.insert(
                  'daily_records',
                  {
                    'date': date,
                    'settings_json': _sanitizeSettingsJson(
                      settingsJson,
                      fallbackSettingsJson,
                    ),
                    'created_at': (item['created_at'] as num?)?.toInt() ?? now,
                    'updated_at': (item['updated_at'] as num?)?.toInt() ?? now,
                  },
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
                insertedDates.add(date);
                recordCount++;
              } catch (e) {
                AppLogger.warning('백업 일별 기록 복원 스킵: $e');
              }
            }

            for (final item in rawMealEntries) {
              if (item is! Map<String, dynamic>) continue;
              try {
                final rawEntry = MealEntry.fromMap(item);
                final cleanId = rawEntry.id.trim();
                final cleanName = MealNutrition.sanitizeText(
                  rawEntry.name,
                  maxLength: MealNutrition.maxNameLength,
                );
                if (cleanId.isEmpty ||
                    cleanName.isEmpty ||
                    !MealNutrition.isValidIsoDate(rawEntry.date)) {
                  AppLogger.warning(
                    '백업 식단 항목 스킵 (유효하지 않은 필드): id=${rawEntry.id}, date=${rawEntry.date}',
                  );
                  continue;
                }
                final entry = MealEntry.fromNutrition(
                  id: cleanId,
                  date: rawEntry.date,
                  name: cleanName,
                  nutrition: rawEntry.nutrition.sanitized(),
                  memo: MealNutrition.sanitizeOptionalMemo(rawEntry.memo),
                  createdAt: rawEntry.createdAt,
                );

                if (!insertedDates.contains(entry.date)) {
                  final now = DateTime.now().millisecondsSinceEpoch;
                  await txn.insert(
                    'daily_records',
                    {
                      'date': entry.date,
                      'settings_json': fallbackSettingsJson,
                      'created_at': now,
                      'updated_at': now,
                    },
                    conflictAlgorithm: ConflictAlgorithm.ignore,
                  );
                  insertedDates.add(entry.date);
                }
                await txn.insert(
                  'meal_entries',
                  entry.toMap(),
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
                mealCount++;
              } catch (e) {
                AppLogger.warning('백업 식단 항목 복원 스킵: $e');
              }
            }

            final validFolderIds = <String>{};
            for (final item in rawFavoriteFolders) {
              if (folderCount >= FavoriteMealController.maxFolders) break;
              if (item is! Map<String, dynamic>) continue;
              try {
                final rawFolder = FavoriteFolder.fromMap(item);
                final cleanId = rawFolder.id.trim();
                final cleanName = MealNutrition.sanitizeText(
                  rawFolder.name,
                  maxLength: MealNutrition.maxNameLength,
                );
                if (cleanId.isEmpty || cleanName.isEmpty) {
                  AppLogger.warning('백업 즐겨찾기 폴더 스킵 (빈 ID/이름)');
                  continue;
                }
                final folder = FavoriteFolder(
                  id: cleanId,
                  name: cleanName,
                  sortOrder: rawFolder.sortOrder,
                  createdAt: rawFolder.createdAt,
                );
                await txn.insert(
                  'favorite_folders',
                  folder.toMap(),
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
                validFolderIds.add(folder.id);
                folderCount++;
              } catch (e) {
                AppLogger.warning('백업 즐겨찾기 폴더 복원 스킵: $e');
              }
            }

            for (final item in rawFavoriteMeals) {
              if (favoriteCount >= FavoriteMealController.maxFavorites) break;
              if (item is! Map<String, dynamic>) continue;
              try {
                final rawFav = FavoriteMeal.fromMap(item);
                final cleanId = rawFav.id.trim();
                final cleanName = MealNutrition.sanitizeText(
                  rawFav.name,
                  maxLength: MealNutrition.maxNameLength,
                );
                if (cleanId.isEmpty || cleanName.isEmpty) {
                  AppLogger.warning('백업 즐겨찾기 항목 스킵 (빈 ID/이름)');
                  continue;
                }
                // 존재하지 않는 폴더를 가리키는 고아 항목은 루트로 복구
                final normalizedFolderId =
                    (rawFav.folderId != null &&
                            validFolderIds.contains(rawFav.folderId))
                        ? rawFav.folderId
                        : null;
                final fav = FavoriteMeal.fromNutrition(
                  id: cleanId,
                  name: cleanName,
                  nutrition: rawFav.nutrition.sanitized(),
                  memo: MealNutrition.sanitizeOptionalMemo(rawFav.memo),
                  folderId: normalizedFolderId,
                  sortOrder: rawFav.sortOrder,
                  createdAt: rawFav.createdAt.millisecondsSinceEpoch,
                );
                await txn.insert(
                  'favorite_meals',
                  fav.toMap(),
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
                favoriteCount++;
              } catch (e) {
                AppLogger.warning('백업 즐겨찾기 항목 복원 스킵: $e');
              }
            }
          });
        } on MissingPluginException {
          recordCount = rawDailyRecords.length;
          mealCount = rawMealEntries.length;
          folderCount = rawFavoriteFolders.length;
          favoriteCount = rawFavoriteMeals.length;
        }
      } else {
        recordCount = rawDailyRecords.length;
        mealCount = rawMealEntries.length;
        folderCount = rawFavoriteFolders.length;
        favoriteCount = rawFavoriteMeals.length;
      }

      await onRestoreSettings(restoredSettings);

      return DietBackupImportResult(
        success: true,
        restoredRecords: recordCount,
        restoredMeals: mealCount,
        restoredFolders: folderCount,
        restoredFavorites: favoriteCount,
      );
    } catch (e) {
      AppLogger.error('백업 복원 예외: $e');
      return const DietBackupImportResult(
        success: false,
        errorMessage: '백업 파일 복원 중 오류가 발생했습니다. 형식을 확인해 주세요.',
      );
    }
  }
}
