import 'nutrient_type.dart';

/// 8가지 영양소와 칼로리를 묶어 다루는 불변 영양 값 객체
class MealNutrition {
  const MealNutrition({
    required this.calories,
    this.carbs = 0,
    this.sugar = 0,
    this.protein = 0,
    this.fat = 0,
    this.saturatedFat = 0,
    this.transFat = 0,
    this.sodium = 0,
    this.cholesterol = 0,
  });

  final double calories;
  final double carbs;
  final double sugar;
  final double protein;
  final double fat;
  final double saturatedFat;
  final double transFat;
  final double sodium;
  final double cholesterol;

  /// 탄수화물·단백질(4kcal/g)·지방(9kcal/g) 기반 자동 칼로리 계산
  static double computeMacroCalories({
    required double carbs,
    required double protein,
    required double fat,
  }) {
    return carbs * 4.0 + protein * 4.0 + fat * 9.0;
  }

  static const double maxCalories = 50000;
  static const double maxMacroGrams = 10000;
  static const double maxMicroMg = 100000;
  static const int maxNameLength = 100;
  static const int maxMemoLength = 500;
  static final RegExp _isoDateRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// 비정상 수치(NaN, Infinity, 음수)를 0으로 보정하고 상한을 적용
  static double sanitizeValue(double value, {double max = maxMacroGrams}) {
    if (!value.isFinite || value < 0) return 0;
    if (value > max) return max;
    return value;
  }

  /// nullable 영양 수치에서 비정상 값(NaN, Infinity, 음수)을 null로 보정
  static double? sanitizeNullableValue(
    double? value, {
    double max = maxMacroGrams,
  }) {
    if (value == null || !value.isFinite || value < 0) return null;
    if (value > max) return max;
    return value;
  }

  /// 문자열을 트림하고 최대 길이로 정규화
  static String sanitizeText(String raw, {required int maxLength}) {
    final trimmed = raw.trim();
    if (trimmed.length <= maxLength) return trimmed;
    return trimmed.substring(0, maxLength).trimRight();
  }

  /// 선택적 메모를 정규화하고 빈 문자열이면 null 반환
  static String? sanitizeOptionalMemo(String? raw) {
    if (raw == null) return null;
    final sanitized = sanitizeText(raw, maxLength: maxMemoLength);
    return sanitized.isEmpty ? null : sanitized;
  }

  /// `yyyy-MM-dd` 형식 및 실제 달력 날짜 유효성 검사
  static bool isValidIsoDate(String date) {
    if (!_isoDateRegex.hasMatch(date)) return false;
    final parts = date.split('-');
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return false;
    final parsed = DateTime(year, month, day);
    return parsed.year == year && parsed.month == month && parsed.day == day;
  }

  /// 모든 영양 수치를 유효 범위로 정제한 새 인스턴스 반환
  MealNutrition sanitized() {
    return MealNutrition(
      calories: sanitizeValue(calories, max: maxCalories),
      carbs: sanitizeValue(carbs, max: maxMacroGrams),
      sugar: sanitizeValue(sugar, max: maxMacroGrams),
      protein: sanitizeValue(protein, max: maxMacroGrams),
      fat: sanitizeValue(fat, max: maxMacroGrams),
      saturatedFat: sanitizeValue(saturatedFat, max: maxMacroGrams),
      transFat: sanitizeValue(transFat, max: maxMacroGrams),
      sodium: sanitizeValue(sodium, max: maxMicroMg),
      cholesterol: sanitizeValue(cholesterol, max: maxMicroMg),
    );
  }

  double valueFor(NutrientType type) {
    switch (type) {
      case NutrientType.carbs:
        return carbs;
      case NutrientType.sugar:
        return sugar;
      case NutrientType.protein:
        return protein;
      case NutrientType.fat:
        return fat;
      case NutrientType.saturatedFat:
        return saturatedFat;
      case NutrientType.transFat:
        return transFat;
      case NutrientType.sodium:
        return sodium;
      case NutrientType.cholesterol:
        return cholesterol;
    }
  }
}

/// 식단 UI 전반에서 일관된 숫자·영양소·시간 포맷을 제공하는 공용 포맷터
abstract final class NutrientFormatter {
  static final RegExp _commaRegex = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');

  static String formatComma(int value) {
    return value
        .toString()
        .replaceAllMapped(_commaRegex, (Match m) => '${m[1]},');
  }

  /// 정수에 가까우면 반올림 정수, 아니면 소수점 첫째 자리로 포맷
  static String formatNumber(double value) {
    if ((value - value.roundToDouble()).abs() < 0.05) {
      return value.round().toString();
    }
    return value.toStringAsFixed(1);
  }

  static String formatNullableNumber(double? value) {
    if (value == null) return '';
    return formatNumber(value);
  }

  static String formatWithUnit(NutrientType type, double value) {
    if (type == NutrientType.saturatedFat || type == NutrientType.transFat) {
      return '${formatNumber(value)}${type.unit}';
    }
    return '${value.round()}${type.unit}';
  }

  static String formatTimeHm(DateTime time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
