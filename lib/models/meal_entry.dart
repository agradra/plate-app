import 'meal_nutrition.dart';

/// 개별 식사 기록 모델 (8개 영양소 + 칼로리 + 메모)
class MealEntry {
  const MealEntry({
    required this.id,
    required this.date,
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
    required this.loggedAt,
  });

  factory MealEntry.fromNutrition({
    required String id,
    required String date,
    required String name,
    required MealNutrition nutrition,
    String? memo,
    required int createdAt,
  }) {
    return MealEntry(
      id: id,
      date: date,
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
      loggedAt: DateTime.fromMillisecondsSinceEpoch(createdAt),
    );
  }

  final String id;
  final String date;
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
  final DateTime loggedAt;

  int get createdAt => loggedAt.millisecondsSinceEpoch;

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
      'date': date,
      'name': name,
      'calories': calories,
      'carbs': carbs,
      'sugar': sugar,
      'protein': protein,
      'fat': fat,
      'saturated_fat': saturatedFat,
      'trans_fat': transFat,
      'sodium': sodium,
      'cholesterol': cholesterol,
      'memo': memo,
      'logged_at': loggedAt.millisecondsSinceEpoch,
    };
  }

  factory MealEntry.fromMap(Map<String, dynamic> map) {
    return MealEntry(
      id: map['id'] as String,
      date: map['date'] as String,
      name: map['name'] as String,
      calories: (map['calories'] as num).toDouble(),
      carbs: (map['carbs'] as num?)?.toDouble() ?? 0,
      sugar: (map['sugar'] as num?)?.toDouble() ?? 0,
      protein: (map['protein'] as num?)?.toDouble() ?? 0,
      fat: (map['fat'] as num?)?.toDouble() ?? 0,
      saturatedFat: (map['saturated_fat'] as num?)?.toDouble() ?? 0,
      transFat: (map['trans_fat'] as num?)?.toDouble() ?? 0,
      sodium: (map['sodium'] as num?)?.toDouble() ?? 0,
      cholesterol: (map['cholesterol'] as num?)?.toDouble() ?? 0,
      memo: map['memo'] as String?,
      loggedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['logged_at'] as num).toInt(),
      ),
    );
  }
}
