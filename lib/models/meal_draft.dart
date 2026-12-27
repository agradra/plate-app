import 'meal_nutrition.dart';

/// 식단 직접 입력·편집 등에 공용으로 쓰는 음식 초안 데이터
class MealDraft {
  const MealDraft({
    required this.name,
    required this.nutrition,
    this.memo,
  });

  final String name;
  final MealNutrition nutrition;
  final String? memo;
}
