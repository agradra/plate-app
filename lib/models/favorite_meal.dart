import 'meal_nutrition.dart';

/// 즐겨찾기 식단 템플릿 모델 (8개 영양소 + 칼로리 + 메모)
class FavoriteMeal {
  const FavoriteMeal({
    required this.id,
    required this.name,
    required this.calories,
    this.carbs = 0,
    this.sugar = 0,
    this.protein = 0,
    this.fat = 0,
    this.saturatedFat = 0,
    this.transFat = 0,
    this.sodium = 0,
    this.cholesterol = 0,
    this.memo,
    this.folderId,
    this.sortOrder = 0,
    required this.createdAt,
  });

  factory FavoriteMeal.fromNutrition({
    required String id,
    required String name,
    required MealNutrition nutrition,
    String? memo,
    String? folderId,
    int sortOrder = 0,
    required int createdAt,
  }) {
    return FavoriteMeal(
      id: id,
      name: name,
      calories: nutrition.calories,
      carbs: nutrition.carbs,
      sugar: nutrition.sugar,
      protein: nutrition.protein,
      fat: nutrition.fat,
      saturatedFat: nutrition.saturatedFat,
      transFat: nutrition.transFat,
      sodium: nutrition.sodium,
      cholesterol: nutrition.cholesterol,
      memo: memo,
      folderId: folderId,
      sortOrder: sortOrder,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAt),
    );
  }

  static const int maxCount = 100;

  final String id;
  final String name;
  final double calories;
  final double carbs;
  final double sugar;
  final double protein;
  final double fat;
  final double saturatedFat;
  final double transFat;
  final double sodium;
  final double cholesterol;
  final String? memo;
  final String? folderId;
  final int sortOrder;
  final DateTime createdAt;

  FavoriteMeal copyWith({
    String? name,
    double? calories,
    double? carbs,
    double? sugar,
    double? protein,
    double? fat,
    double? saturatedFat,
    double? transFat,
    double? sodium,
    double? cholesterol,
    String? memo,
    bool clearMemo = false,
    String? folderId,
    bool clearFolderId = false,
    int? sortOrder,
  }) {
    return FavoriteMeal(
      id: id,
      name: name ?? this.name,
      calories: calories ?? this.calories,
      carbs: carbs ?? this.carbs,
      sugar: sugar ?? this.sugar,
      protein: protein ?? this.protein,
      fat: fat ?? this.fat,
      saturatedFat: saturatedFat ?? this.saturatedFat,
      transFat: transFat ?? this.transFat,
      sodium: sodium ?? this.sodium,
      cholesterol: cholesterol ?? this.cholesterol,
      memo: clearMemo ? null : (memo ?? this.memo),
      folderId: clearFolderId ? null : (folderId ?? this.folderId),
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
    );
  }

  FavoriteMeal copyWithFolderId(String? nextFolderId) => copyWith(
        folderId: nextFolderId,
        clearFolderId: nextFolderId == null,
      );

  MealNutrition get nutrition => MealNutrition(
        calories: calories,
        carbs: carbs,
        sugar: sugar,
        protein: protein,
        fat: fat,
        saturatedFat: saturatedFat,
        transFat: transFat,
        sodium: sodium,
        cholesterol: cholesterol,
      );

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      ...nutrition.toDbMap(),
      'memo': memo,
      'folder_id': folderId,
      'sort_order': sortOrder,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory FavoriteMeal.fromMap(Map<String, dynamic> map) {
    final nutrition = MealNutrition.fromDbMap(map);
    return FavoriteMeal.fromNutrition(
      id: map['id'] as String,
      name: map['name'] as String,
      nutrition: nutrition,
      memo: map['memo'] as String?,
      folderId: map['folder_id'] as String?,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      createdAt: (map['created_at'] as num).toInt(),
    );
  }
}
