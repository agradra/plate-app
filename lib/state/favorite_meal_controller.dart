import 'package:flutter/foundation.dart';

import '../models/favorite_folder.dart';
import '../models/favorite_meal.dart';
import '../models/meal_nutrition.dart';
import '../services/app_logger.dart';
import '../services/favorite_meal_repository.dart';
import 'safe_change_notifier.dart';

/// 즐겨찾기 식단 목록 및 폴더를 관리하는 컨트롤러
class FavoriteMealController extends ChangeNotifier with SafeChangeNotifier {
  FavoriteMealController({FavoriteMealRepository? repository})
      : _repository = repository ?? const FavoriteMealRepository();

  static const int maxFavorites = FavoriteMeal.maxCount;
  static const int maxFolders = FavoriteFolder.maxCount;

  final FavoriteMealRepository _repository;
  final List<FavoriteMeal> _favorites = [];
  final List<FavoriteFolder> _folders = [];
  List<FavoriteMeal>? _unmodifiableFavoritesCache;
  List<FavoriteFolder>? _unmodifiableFoldersCache;
  Map<String?, List<FavoriteMeal>>? _groupedFavoritesCache;
  Future<void> _persistChain = Future<void>.value();
  int _seq = 0;
  int _loadSeq = 0;

  List<FavoriteMeal> get favorites =>
      _unmodifiableFavoritesCache ??= List.unmodifiable(_favorites);
  List<FavoriteFolder> get folders =>
      _unmodifiableFoldersCache ??= List.unmodifiable(_folders);
  bool get isFavoritesFull => _favorites.length >= maxFavorites;
  bool get isFoldersFull => _folders.length >= maxFolders;

  Map<String?, List<FavoriteMeal>> get _groupedFavorites {
    final cached = _groupedFavoritesCache;
    if (cached != null) return cached;
    final map = <String?, List<FavoriteMeal>>{};
    for (final item in _favorites) {
      (map[item.folderId] ??= <FavoriteMeal>[]).add(item);
    }
    return _groupedFavoritesCache = {
      for (final entry in map.entries)
        entry.key: List<FavoriteMeal>.unmodifiable(entry.value),
    };
  }

  void _invalidateFavoritesCache() {
    _unmodifiableFavoritesCache = null;
    _groupedFavoritesCache = null;
  }

  void _invalidateFoldersCache() {
    _unmodifiableFoldersCache = null;
  }

  List<FavoriteMeal> get rootFavorites => _groupedFavorites[null] ?? const [];

  List<FavoriteMeal> favoritesInFolder(String folderId) =>
      _groupedFavorites[folderId] ?? const [];

  bool _hasFolder(String folderId) => _folders.any((f) => f.id == folderId);

  List<FavoriteMeal> _reindexSectionSortOrders(String? folderId) {
    final changed = <FavoriteMeal>[];
    var order = 0;
    for (var i = 0; i < _favorites.length; i++) {
      final item = _favorites[i];
      if (item.folderId == folderId) {
        if (item.sortOrder != order) {
          final next = item.copyWith(sortOrder: order);
          _favorites[i] = next;
          changed.add(next);
        }
        order++;
      }
    }
    return changed;
  }

  List<FavoriteFolder> _reindexFolderSortOrders() {
    final changed = <FavoriteFolder>[];
    for (var i = 0; i < _folders.length; i++) {
      final folder = _folders[i];
      if (folder.sortOrder != i) {
        final next = folder.copyWith(sortOrder: i);
        _folders[i] = next;
        changed.add(next);
      }
    }
    return changed;
  }

  Future<void> _runMutation({
    required String errorLabel,
    required Future<void> Function() persist,
    List<FavoriteMeal>? prevFavorites,
    List<FavoriteFolder>? prevFolders,
  }) {
    final mutationSeq = ++_loadSeq;
    _invalidateFavoritesCache();
    _invalidateFoldersCache();
    safeNotify();
    final op = _persistChain.then((_) async {
      try {
        await persist();
      } catch (e) {
        AppLogger.error('$errorLabel (롤백): $e');
        if (!isDisposed && mutationSeq == _loadSeq) {
          if (prevFavorites != null) {
            _favorites
              ..clear()
              ..addAll(prevFavorites);
            _invalidateFavoritesCache();
          }
          if (prevFolders != null) {
            _folders
              ..clear()
              ..addAll(prevFolders);
            _invalidateFoldersCache();
          }
          safeNotify();
        }
        rethrow;
      }
    });
    _persistChain = op.catchError((_) {});
    return op;
  }

  Future<void> load() async {
    final seq = ++_loadSeq;
    await _persistChain;
    if (isDisposed || seq != _loadSeq) return;
    final results = await Future.wait([
      _repository.fetchAll(),
      _repository.fetchAllFolders(),
    ]);
    if (isDisposed || seq != _loadSeq) return;
    final loadedFavorites = results[0] as List<FavoriteMeal>;
    final loadedFolders = results[1] as List<FavoriteFolder>;
    final folderIds = loadedFolders.map((f) => f.id).toSet();

    final orphanIds = <String>[];
    final cleanedFavorites = <FavoriteMeal>[];
    for (final fav in loadedFavorites) {
      if (fav.folderId != null && !folderIds.contains(fav.folderId)) {
        orphanIds.add(fav.id);
        cleanedFavorites.add(fav.copyWithFolderId(null));
      } else {
        cleanedFavorites.add(fav);
      }
    }

    _favorites
      ..clear()
      ..addAll(cleanedFavorites);
    _folders
      ..clear()
      ..addAll(loadedFolders);
    _invalidateFavoritesCache();
    _invalidateFoldersCache();
    safeNotify();

    if (orphanIds.isNotEmpty) {
      await _repository.updateMealsFolder(orphanIds, null);
    }
  }

  /// 메모를 제외한 이름·칼로리·8대 영양소가 모두 동일한 즐겨찾기가 이미 있는지 검사
  bool hasDuplicateFavorite({
    required String name,
    required MealNutrition nutrition,
    String? excludeId,
  }) {
    final trimmedName = MealNutrition.sanitizeText(
      name,
      maxLength: MealNutrition.maxNameLength,
    );
    if (trimmedName.isEmpty) return false;
    final cleanNutrition = nutrition.sanitized();
    for (final item in _favorites) {
      if (item.id == excludeId) continue;
      if (item.name == trimmedName &&
          item.nutrition.hasSameValues(cleanNutrition)) {
        return true;
      }
    }
    return false;
  }

  Future<FavoriteMeal?> addFavorite({
    required String name,
    required MealNutrition nutrition,
    String? memo,
    String? folderId,
  }) async {
    if (_favorites.length >= maxFavorites) return null;
    final trimmedName = MealNutrition.sanitizeText(
      name,
      maxLength: MealNutrition.maxNameLength,
    );
    if (trimmedName.isEmpty) return null;

    final cleanNutrition = nutrition.sanitized();
    if (hasDuplicateFavorite(name: trimmedName, nutrition: cleanNutrition)) {
      return null;
    }

    final resolvedFolderId =
        (folderId != null && _hasFolder(folderId)) ? folderId : null;

    final now = DateTime.now();
    _seq += 1;
    final meal = FavoriteMeal.fromNutrition(
      id: 'fav_${now.microsecondsSinceEpoch}_$_seq',
      name: trimmedName,
      nutrition: cleanNutrition,
      memo: MealNutrition.sanitizeOptionalMemo(memo),
      folderId: resolvedFolderId,
      sortOrder: 0,
      createdAt: now.millisecondsSinceEpoch,
    );

    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    _favorites.insert(0, meal);
    final reindexed = _reindexSectionSortOrders(resolvedFolderId);

    await _runMutation(
      errorLabel: '즐겨찾기 추가 실패',
      prevFavorites: prevFavorites,
      persist: () => _repository.insertWithSortOrders(meal, reindexed),
    );
    return meal;
  }

  Future<FavoriteMeal?> updateFavorite({
    required String id,
    required String name,
    required MealNutrition nutrition,
    String? memo,
  }) async {
    final index = _favorites.indexWhere((e) => e.id == id);
    if (index == -1) return null;

    final trimmedName = MealNutrition.sanitizeText(
      name,
      maxLength: MealNutrition.maxNameLength,
    );
    if (trimmedName.isEmpty) return null;

    final cleanNutrition = nutrition.sanitized();
    if (hasDuplicateFavorite(
      name: trimmedName,
      nutrition: cleanNutrition,
      excludeId: id,
    )) {
      return null;
    }
    final cleanMemo = MealNutrition.sanitizeOptionalMemo(memo);
    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    final updated = _favorites[index].copyWith(
      name: trimmedName,
      calories: cleanNutrition.calories,
      carbs: cleanNutrition.carbs,
      sugar: cleanNutrition.sugar,
      protein: cleanNutrition.protein,
      fat: cleanNutrition.fat,
      saturatedFat: cleanNutrition.saturatedFat,
      transFat: cleanNutrition.transFat,
      sodium: cleanNutrition.sodium,
      cholesterol: cleanNutrition.cholesterol,
      memo: cleanMemo,
      clearMemo: cleanMemo == null,
    );
    _favorites[index] = updated;

    await _runMutation(
      errorLabel: '즐겨찾기 수정 실패',
      prevFavorites: prevFavorites,
      persist: () => _repository.insert(updated),
    );
    return updated;
  }

  Future<void> removeFavorite(String id) async {
    if (!_favorites.any((item) => item.id == id)) return;
    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    _favorites.removeWhere((item) => item.id == id);
    await _runMutation(
      errorLabel: '즐겨찾기 삭제 실패',
      prevFavorites: prevFavorites,
      persist: () => _repository.delete(id),
    );
  }

  Future<void> removeFavorites(Iterable<String> ids) async {
    final targetSet = ids.toSet();
    if (targetSet.isEmpty) return;
    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    _favorites.removeWhere((item) => targetSet.contains(item.id));
    await _runMutation(
      errorLabel: '즐겨찾기 일괄 삭제 실패 (${targetSet.length}건)',
      prevFavorites: prevFavorites,
      persist: () => _repository.deleteMany(targetSet),
    );
  }

  Future<void> moveFavoritesToFolder({
    required List<String> mealIds,
    required String? folderId,
  }) async {
    final resolvedFolderId =
        (folderId != null && _hasFolder(folderId)) ? folderId : null;
    if (folderId != null && resolvedFolderId == null) return;

    final idSet = mealIds.toSet();
    if (idSet.isEmpty) return;

    final moved = <FavoriteMeal>[];
    final remaining = <FavoriteMeal>[];
    for (final item in _favorites) {
      if (idSet.contains(item.id)) {
        moved.add(item.copyWithFolderId(resolvedFolderId));
      } else {
        remaining.add(item);
      }
    }
    if (moved.isEmpty) return;

    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    _favorites
      ..clear()
      ..addAll(moved)
      ..addAll(remaining);
    final reindexed = _reindexSectionSortOrders(resolvedFolderId);

    await _runMutation(
      errorLabel: '즐겨찾기 폴더 이동 실패 (${moved.length}건)',
      prevFavorites: prevFavorites,
      persist: () => _repository.moveAndReorderMeals(
        moved.map((e) => e.id).toList(),
        resolvedFolderId,
        reindexed,
      ),
    );
  }

  Future<void> reorderFavorites({
    required List<String> orderedIds,
    String? folderId,
  }) async {
    if (orderedIds.isEmpty) return;
    final byId = <String, FavoriteMeal>{
      for (final item in _favorites) item.id: item,
    };
    final reordered = <FavoriteMeal>[];
    final seen = <String>{};
    for (final id in orderedIds) {
      final item = byId[id];
      if (item != null && item.folderId == folderId && seen.add(id)) {
        reordered.add(item.copyWith(sortOrder: reordered.length));
      }
    }
    for (final item in _favorites) {
      if (item.folderId == folderId && seen.add(item.id)) {
        reordered.add(item.copyWith(sortOrder: reordered.length));
      }
    }
    if (reordered.isEmpty) return;

    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    var cursor = 0;
    for (var i = 0; i < _favorites.length; i++) {
      if (seen.contains(_favorites[i].id)) {
        _favorites[i] = reordered[cursor++];
      }
    }
    await _runMutation(
      errorLabel: '즐겨찾기 순서 변경 실패',
      prevFavorites: prevFavorites,
      persist: () => _repository.updateSortOrders(reordered),
    );
  }

  Future<FavoriteFolder?> addFolder(
    String name, {
    FavoriteFolderColor color = FavoriteFolderColor.white,
  }) async {
    if (_folders.length >= maxFolders) return null;
    final trimmed = MealNutrition.sanitizeText(
      name,
      maxLength: MealNutrition.maxNameLength,
    );
    if (trimmed.isEmpty) return null;

    final now = DateTime.now();
    _seq += 1;
    final folder = FavoriteFolder(
      id: 'folder_${now.microsecondsSinceEpoch}_$_seq',
      name: trimmed,
      color: color,
      sortOrder: 0,
      createdAt: now,
    );
    final prevFolders = List<FavoriteFolder>.from(_folders);
    _folders.insert(0, folder);
    final reindexed = _reindexFolderSortOrders();

    await _runMutation(
      errorLabel: '즐겨찾기 폴더 생성 실패',
      prevFolders: prevFolders,
      persist: () => _repository.insertFolderWithSortOrders(folder, reindexed),
    );
    return folder;
  }

  Future<void> removeFolder(String folderId) async {
    final prevFolders = List<FavoriteFolder>.from(_folders);
    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    _folders.removeWhere((f) => f.id == folderId);
    _favorites.removeWhere((e) => e.folderId == folderId);
    await _runMutation(
      errorLabel: '즐겨찾기 폴더 삭제 실패',
      prevFolders: prevFolders,
      prevFavorites: prevFavorites,
      persist: () => _repository.deleteFolder(folderId),
    );
  }

  Future<void> updateFolder(
    String folderId, {
    required String name,
    required FavoriteFolderColor color,
  }) async {
    final trimmed = MealNutrition.sanitizeText(
      name,
      maxLength: MealNutrition.maxNameLength,
    );
    if (trimmed.isEmpty) return;
    final index = _folders.indexWhere((f) => f.id == folderId);
    if (index == -1) return;
    final prevFolders = List<FavoriteFolder>.from(_folders);
    _folders[index] = _folders[index].copyWith(name: trimmed, color: color);
    await _runMutation(
      errorLabel: '즐겨찾기 폴더 수정 실패',
      prevFolders: prevFolders,
      persist: () => _repository.updateFolder(
        folderId,
        name: trimmed,
        color: color,
      ),
    );
  }

  Future<void> reorderFolders(List<String> orderedIds) async {
    if (orderedIds.isEmpty) return;
    final byId = <String, FavoriteFolder>{
      for (final folder in _folders) folder.id: folder,
    };
    final reordered = <FavoriteFolder>[];
    final seen = <String>{};
    for (final id in orderedIds) {
      final folder = byId[id];
      if (folder != null && seen.add(id)) {
        reordered.add(folder.copyWith(sortOrder: reordered.length));
      }
    }
    for (final folder in _folders) {
      if (seen.add(folder.id)) {
        reordered.add(folder.copyWith(sortOrder: reordered.length));
      }
    }
    if (reordered.isEmpty) return;
    final prevFolders = List<FavoriteFolder>.from(_folders);
    _folders
      ..clear()
      ..addAll(reordered);
    await _runMutation(
      errorLabel: '즐겨찾기 폴더 순서 변경 실패',
      prevFolders: prevFolders,
      persist: () => _repository.updateFolderSortOrders(reordered),
    );
  }
}
