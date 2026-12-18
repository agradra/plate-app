import 'package:material_ui/material_ui.dart';
import '../models/favorite_folder.dart';
import '../models/favorite_meal.dart';
import '../models/meal_nutrition.dart';
import '../services/favorite_meal_repository.dart';
import 'safe_change_notifier.dart';

/// 즐겨찾기 식단 목록 및 폴더를 관리하는 컨트롤러
class FavoriteMealController extends ChangeNotifier with SafeChangeNotifier {
  FavoriteMealController({FavoriteMealRepository? repository})
      : _repository = repository ?? const FavoriteMealRepository();

  static const int maxFavorites = 100;
  static const int maxFolders = 50;

  final FavoriteMealRepository _repository;
  final List<FavoriteMeal> _favorites = [];
  final List<FavoriteFolder> _folders = [];
  int _seq = 0;
  int _loadSeq = 0;

  List<FavoriteMeal> get favorites => List.unmodifiable(_favorites);
  List<FavoriteFolder> get folders => List.unmodifiable(_folders);
  bool get isFavoritesFull => _favorites.length >= maxFavorites;
  bool get isFoldersFull => _folders.length >= maxFolders;
  List<FavoriteMeal> get rootFavorites =>
      List.unmodifiable(_favorites.where((e) => e.folderId == null));

  List<FavoriteMeal> favoritesInFolder(String folderId) =>
      List.unmodifiable(_favorites.where((e) => e.folderId == folderId));

  bool _hasFolder(String folderId) => _folders.any((f) => f.id == folderId);

  List<FavoriteMeal> _reindexSectionSortOrders(String? folderId) {
    final updated = <FavoriteMeal>[];
    var order = 0;
    for (var i = 0; i < _favorites.length; i++) {
      final item = _favorites[i];
      if (item.folderId == folderId) {
        final next = item.sortOrder == order
            ? item
            : item.copyWith(sortOrder: order);
        _favorites[i] = next;
        updated.add(next);
        order++;
      }
    }
    return updated;
  }

  List<FavoriteFolder> _reindexFolderSortOrders() {
    final updated = <FavoriteFolder>[];
    for (var i = 0; i < _folders.length; i++) {
      final folder = _folders[i];
      final next =
          folder.sortOrder == i ? folder : folder.copyWith(sortOrder: i);
      _folders[i] = next;
      updated.add(next);
    }
    return updated;
  }

  Future<void> load() async {
    final seq = ++_loadSeq;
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
    safeNotify();

    if (orphanIds.isNotEmpty) {
      await _repository.updateMealsFolder(orphanIds, null);
    }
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

    final resolvedFolderId =
        (folderId != null && _hasFolder(folderId)) ? folderId : null;

    final now = DateTime.now();
    _seq += 1;
    final meal = FavoriteMeal.fromNutrition(
      id: 'fav_${now.microsecondsSinceEpoch}_$_seq',
      name: trimmedName,
      nutrition: nutrition.sanitized(),
      memo: MealNutrition.sanitizeOptionalMemo(memo),
      folderId: resolvedFolderId,
      sortOrder: 0,
      createdAt: now.millisecondsSinceEpoch,
    );

    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    _favorites.insert(0, meal);
    final reindexed = _reindexSectionSortOrders(resolvedFolderId);
    safeNotify();

    try {
      await _repository.insertWithSortOrders(meal, reindexed);
    } catch (_) {
      _favorites
        ..clear()
        ..addAll(prevFavorites);
      safeNotify();
      rethrow;
    }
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
    safeNotify();

    try {
      await _repository.insert(updated);
    } catch (_) {
      _favorites
        ..clear()
        ..addAll(prevFavorites);
      safeNotify();
      rethrow;
    }
    return updated;
  }

  Future<void> removeFavorite(String id) async {
    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    _favorites.removeWhere((item) => item.id == id);
    safeNotify();
    try {
      await _repository.delete(id);
    } catch (_) {
      _favorites
        ..clear()
        ..addAll(prevFavorites);
      safeNotify();
      rethrow;
    }
  }

  Future<void> removeFavorites(Iterable<String> ids) async {
    final targetSet = ids.toSet();
    if (targetSet.isEmpty) return;
    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    _favorites.removeWhere((item) => targetSet.contains(item.id));
    safeNotify();
    try {
      await _repository.deleteMany(targetSet);
    } catch (_) {
      _favorites
        ..clear()
        ..addAll(prevFavorites);
      safeNotify();
      rethrow;
    }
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
    safeNotify();

    try {
      await _repository.moveAndReorderMeals(
        moved.map((e) => e.id).toList(),
        resolvedFolderId,
        reindexed,
      );
    } catch (_) {
      _favorites
        ..clear()
        ..addAll(prevFavorites);
      safeNotify();
      rethrow;
    }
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
    for (var i = 0; i < orderedIds.length; i++) {
      final item = byId[orderedIds[i]];
      if (item != null && item.folderId == folderId) {
        reordered.add(item.copyWith(sortOrder: i));
      }
    }
    if (reordered.isEmpty) return;

    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    final reorderedMap = {for (final item in reordered) item.id: item};
    var cursor = 0;
    for (var i = 0; i < _favorites.length; i++) {
      final current = _favorites[i];
      if (reorderedMap.containsKey(current.id)) {
        _favorites[i] = reordered[cursor++];
      }
    }
    safeNotify();
    try {
      await _repository.updateSortOrders(reordered);
    } catch (_) {
      _favorites
        ..clear()
        ..addAll(prevFavorites);
      safeNotify();
      rethrow;
    }
  }

  Future<FavoriteFolder?> addFolder(String name) async {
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
      sortOrder: 0,
      createdAt: now,
    );
    final prevFolders = List<FavoriteFolder>.from(_folders);
    _folders.insert(0, folder);
    final reindexed = _reindexFolderSortOrders();
    safeNotify();

    try {
      await _repository.insertFolderWithSortOrders(folder, reindexed);
    } catch (_) {
      _folders
        ..clear()
        ..addAll(prevFolders);
      safeNotify();
      rethrow;
    }
    return folder;
  }

  Future<void> removeFolder(String folderId) async {
    final prevFolders = List<FavoriteFolder>.from(_folders);
    final prevFavorites = List<FavoriteMeal>.from(_favorites);
    _folders.removeWhere((f) => f.id == folderId);
    _favorites.removeWhere((e) => e.folderId == folderId);
    safeNotify();
    try {
      await _repository.deleteFolder(folderId);
    } catch (_) {
      _folders
        ..clear()
        ..addAll(prevFolders);
      _favorites
        ..clear()
        ..addAll(prevFavorites);
      safeNotify();
      rethrow;
    }
  }

  Future<void> renameFolder(String folderId, String name) async {
    final trimmed = MealNutrition.sanitizeText(
      name,
      maxLength: MealNutrition.maxNameLength,
    );
    if (trimmed.isEmpty) return;
    final index = _folders.indexWhere((f) => f.id == folderId);
    if (index == -1) return;
    final prevFolders = List<FavoriteFolder>.from(_folders);
    _folders[index] = _folders[index].copyWith(name: trimmed);
    safeNotify();
    try {
      await _repository.renameFolder(folderId, trimmed);
    } catch (_) {
      _folders
        ..clear()
        ..addAll(prevFolders);
      safeNotify();
      rethrow;
    }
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
    safeNotify();
    try {
      await _repository.updateFolderSortOrders(reordered);
    } catch (_) {
      _folders
        ..clear()
        ..addAll(prevFolders);
      safeNotify();
      rethrow;
    }
  }
}
