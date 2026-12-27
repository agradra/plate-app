import 'package:flutter/services.dart';

import '../models/meal_nutrition.dart';
import '../models/nutrient_type.dart';

/// 최댓값과 소수점 자릿수를 입력 시점에 실시간으로 제한하는 숫자 포매터
class BoundedDecimalTextInputFormatter extends TextInputFormatter {
  BoundedDecimalTextInputFormatter({
    required this.maxValue,
    this.maxDecimalPlaces = 1,
  })  : assert(maxValue >= 0),
        assert(maxDecimalPlaces >= 0),
        _pattern = maxDecimalPlaces == 0
            ? RegExp(r'^\d+$')
            : RegExp('^\\d*(\\.\\d{0,$maxDecimalPlaces})?\$');

  final double maxValue;
  final int maxDecimalPlaces;
  final RegExp _pattern;

  static final BoundedDecimalTextInputFormatter calories =
      BoundedDecimalTextInputFormatter(
    maxValue: MealNutrition.maxCalories,
    maxDecimalPlaces: 0,
  );

  static final BoundedDecimalTextInputFormatter macroGrams =
      BoundedDecimalTextInputFormatter(maxValue: MealNutrition.maxMacroGrams);

  static final BoundedDecimalTextInputFormatter microMg =
      BoundedDecimalTextInputFormatter(maxValue: MealNutrition.maxMicroMg);

  static BoundedDecimalTextInputFormatter forNutrient(NutrientType type) {
    switch (type) {
      case NutrientType.sodium:
      case NutrientType.cholesterol:
        return microMg;
      case NutrientType.carbs:
      case NutrientType.sugar:
      case NutrientType.protein:
      case NutrientType.fat:
      case NutrientType.saturatedFat:
      case NutrientType.transFat:
        return macroGrams;
    }
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    if (!_pattern.hasMatch(text)) return oldValue;
    if (text == '.') {
      return maxDecimalPlaces > 0 ? newValue : oldValue;
    }
    final parsed = double.tryParse(text);
    if (parsed == null || !parsed.isFinite || parsed > maxValue) {
      return oldValue;
    }
    return newValue;
  }
}
