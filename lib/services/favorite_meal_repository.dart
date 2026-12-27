import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import '../models/favorite_folder.dart';
import '../models/favorite_meal.dart';
import 'app_services.dart';
import 'database_service.dart';

/// 즐겨찾기 식단(`favorite_meals`) SQLite 저장소
class FavoriteMealRepository {
  const FavoriteMealRepository({this.databaseService});

  final DatabaseService? databaseService;

  DatabaseService? get _resolvedDb {
    if (databaseService != null) return databaseService;
    return AppServices.isInitialized ? AppServices.instance.database : null;
  }

  Future<List<FavoriteMeal>> fetchAll() async {
    final dbService = _resolvedDb;
    if (dbService == null) return const [];

    try {
      final db = await dbService.database;
      final rows = await db.query(
        'favorite_meals',
        orderBy: 'sort_order ASC, created_at DESC',
      );
      return rows.map(FavoriteMeal.fromMap).toList();
    } on MissingPluginException {
      return const [];
    }
  }

  Future<void> insert(FavoriteMeal meal) async {
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.insert(
        'favorite_meals',
        meal.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  /// 즐겨찾기 항목 추가와 섹션 내 정렬 순서 갱신을 단일 트랜잭션으로 처리
  Future<void> insertWithSortOrders(
    FavoriteMeal meal,
    List<FavoriteMeal> reindexed,
  ) async {
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.transaction((txn) async {
        final batch = txn.batch();
        batch.insert(
          'favorite_meals',
          meal.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        for (final item in reindexed) {
          if (item.id == meal.id) continue;
          batch.update(
            'favorite_meals',
            {'sort_order': item.sortOrder},
            where: 'id = ?',
            whereArgs: [item.id],
          );
        }
        await batch.commit(noResult: true);
      });
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  Future<void> delete(String id) async {
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.delete(
        'favorite_meals',
        where: 'id = ?',
        whereArgs: [id],
      );
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  Future<void> deleteMany(Iterable<String> ids) async {
    final idList = ids.toList();
    if (idList.isEmpty) return;
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      final placeholders = List.filled(idList.length, '?').join(', ');
      await db.delete(
        'favorite_meals',
        where: 'id IN ($placeholders)',
        whereArgs: idList,
      );
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  Future<void> updateMealsFolder(List<String> mealIds, String? folderId) async {
    if (mealIds.isEmpty) return;
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      final placeholders = List.filled(mealIds.length, '?').join(', ');
      await db.update(
        'favorite_meals',
        {'folder_id': folderId},
        where: 'id IN ($placeholders)',
        whereArgs: mealIds,
      );
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  /// 즐겨찾기 폴더 이동과 대상 섹션 내 정렬 순서 갱신을 단일 트랜잭션으로 처리
  Future<void> moveAndReorderMeals(
    List<String> mealIds,
    String? folderId,
    List<FavoriteMeal> reindexed,
  ) async {
    if (mealIds.isEmpty) return;
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.transaction((txn) async {
        final batch = txn.batch();
        final placeholders = List.filled(mealIds.length, '?').join(', ');
        batch.update(
          'favorite_meals',
          {'folder_id': folderId},
          where: 'id IN ($placeholders)',
          whereArgs: mealIds,
        );
        for (final meal in reindexed) {
          batch.update(
            'favorite_meals',
            {'sort_order': meal.sortOrder},
            where: 'id = ?',
            whereArgs: [meal.id],
          );
        }
        await batch.commit(noResult: true);
      });
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  Future<void> updateSortOrders(List<FavoriteMeal> meals) async {
    if (meals.isEmpty) return;
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final meal in meals) {
          batch.update(
            'favorite_meals',
            {'sort_order': meal.sortOrder},
            where: 'id = ?',
            whereArgs: [meal.id],
          );
        }
        await batch.commit(noResult: true);
      });
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  Future<List<FavoriteFolder>> fetchAllFolders() async {
    final dbService = _resolvedDb;
    if (dbService == null) return const [];

    try {
      final db = await dbService.database;
      final rows = await db.query(
        'favorite_folders',
        orderBy: 'sort_order ASC, created_at DESC',
      );
      return rows.map(FavoriteFolder.fromMap).toList();
    } on MissingPluginException {
      return const [];
    }
  }

  /// 폴더 추가와 전체 폴더 정렬 순서 갱신을 단일 트랜잭션으로 처리
  Future<void> insertFolderWithSortOrders(
    FavoriteFolder folder,
    List<FavoriteFolder> reindexed,
  ) async {
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.transaction((txn) async {
        final batch = txn.batch();
        batch.insert(
          'favorite_folders',
          folder.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        for (final item in reindexed) {
          if (item.id == folder.id) continue;
          batch.update(
            'favorite_folders',
            {'sort_order': item.sortOrder},
            where: 'id = ?',
            whereArgs: [item.id],
          );
        }
        await batch.commit(noResult: true);
      });
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  Future<void> deleteFolder(String folderId) async {
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.transaction((txn) async {
        await txn.delete(
          'favorite_meals',
          where: 'folder_id = ?',
          whereArgs: [folderId],
        );
        await txn.delete(
          'favorite_folders',
          where: 'id = ?',
          whereArgs: [folderId],
        );
      });
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  Future<void> updateFolder(
    String folderId, {
    required String name,
    required FavoriteFolderColor color,
  }) async {
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.update(
        'favorite_folders',
        {'name': name, 'color': color.key},
        where: 'id = ?',
        whereArgs: [folderId],
      );
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }

  Future<void> updateFolderSortOrders(List<FavoriteFolder> folders) async {
    if (folders.isEmpty) return;
    final dbService = _resolvedDb;
    if (dbService == null) return;

    try {
      final db = await dbService.database;
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final folder in folders) {
          batch.update(
            'favorite_folders',
            {'sort_order': folder.sortOrder},
            where: 'id = ?',
            whereArgs: [folder.id],
          );
        }
        await batch.commit(noResult: true);
      });
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 sqflite 플랫폼 채널이 없는 경우 무시
    }
  }
}
