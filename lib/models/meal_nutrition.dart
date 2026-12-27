import 'dart:math' as math;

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

  /// 탄수화물·단백질(4kcal/g)·지방(9kcal/g) 기반 자동 칼로리 계산 (정수 반올림)
  static double computeMacroCalories({
    required double carbs,
    required double protein,
    required double fat,
  }) {
    final safeC = carbs.isFinite && carbs > 0 ? carbs : 0.0;
    final safeP = protein.isFinite && protein > 0 ? protein : 0.0;
    final safeF = fat.isFinite && fat > 0 ? fat : 0.0;
    return roundToDecimalPlaces(safeC * 4.0 + safeP * 4.0 + safeF * 9.0, 0);
  }

  /// 여러 영양 값 객체의 합계를 반환
  static MealNutrition sum(Iterable<MealNutrition> items) {
    var calories = 0.0;
    var carbs = 0.0;
    var sugar = 0.0;
    var protein = 0.0;
    var fat = 0.0;
    var saturatedFat = 0.0;
    var transFat = 0.0;
    var sodium = 0.0;
    var cholesterol = 0.0;
    for (final item in items) {
      calories += item.calories;
      carbs += item.carbs;
      sugar += item.sugar;
      protein += item.protein;
      fat += item.fat;
      saturatedFat += item.saturatedFat;
      transFat += item.transFat;
      sodium += item.sodium;
      cholesterol += item.cholesterol;
    }
    return MealNutrition(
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
  }

  /// SQLite 행 맵에서 영양소 필드만 추출
  static MealNutrition fromDbMap(Map<String, dynamic> map) {
    return MealNutrition(
      calories: (map['calories'] as num).toDouble(),
      carbs: (map['carbs'] as num?)?.toDouble() ?? 0,
      sugar: (map['sugar'] as num?)?.toDouble() ?? 0,
      protein: (map['protein'] as num?)?.toDouble() ?? 0,
      fat: (map['fat'] as num?)?.toDouble() ?? 0,
      saturatedFat: (map['saturated_fat'] as num?)?.toDouble() ?? 0,
      transFat: (map['trans_fat'] as num?)?.toDouble() ?? 0,
      sodium: (map['sodium'] as num?)?.toDouble() ?? 0,
      cholesterol: (map['cholesterol'] as num?)?.toDouble() ?? 0,
    );
  }

  /// SQLite 저장용 영양소 컬럼 맵
  Map<String, dynamic> toDbMap() {
    return {
      'calories': calories,
      'carbs': carbs,
      'sugar': sugar,
      'protein': protein,
      'fat': fat,
      'saturated_fat': saturatedFat,
      'trans_fat': transFat,
      'sodium': sodium,
      'cholesterol': cholesterol,
    };
  }

  static const double maxCalories = 50000;
  static const double maxMacroGrams = 10000;
  static const double maxMicroMg = 100000;
  static const int maxNameLength = 100;
  static const int maxMemoLength = 500;
  static final RegExp _isoDateRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// 지정 소수 자릿수로 반올림 (`-0.0` 및 비유한 값 정규화)
  static double roundToDecimalPlaces(double value, int decimalPlaces) {
    if (!value.isFinite) return 0.0;
    final double rounded;
    if (decimalPlaces <= 0) {
      rounded = value.roundToDouble();
    } else if (decimalPlaces == 1) {
      rounded = (value * 10).round() / 10.0;
    } else {
      final factor = math.pow(10, decimalPlaces);
      rounded = (value * factor).round() / factor;
    }
    return rounded == 0 ? 0.0 : rounded;
  }

  /// 지정 소수 자릿수로 내림 (상한선 계산 시 초과 방지, `-0.0` 및 비유한 값 정규화)
  static double floorToDecimalPlaces(double value, int decimalPlaces) {
    if (!value.isFinite) return 0.0;
    final double floored;
    if (decimalPlaces <= 0) {
      floored = (value + 1e-9).floorToDouble();
    } else if (decimalPlaces == 1) {
      floored = ((value * 10) + 1e-9).floor() / 10.0;
    } else {
      final factor = math.pow(10, decimalPlaces);
      floored = ((value * factor) + 1e-9).floor() / factor;
    }
    return floored == 0 ? 0.0 : floored;
  }

  /// 비정상 수치(NaN, Infinity, 음수)를 0으로 보정하고 상한 및 소수 자릿수 반올림 적용
  static double sanitizeValue(
    double value, {
    double max = maxMacroGrams,
    int decimalPlaces = 1,
  }) {
    if (!value.isFinite || value < 0) return 0;
    final clamped = value > max ? max : value;
    return roundToDecimalPlaces(clamped, decimalPlaces);
  }

  /// nullable 영양 수치에서 비정상 값(NaN, Infinity, 음수)을 null로 보정하고 상한 및 소수 자릿수 반올림 적용
  static double? sanitizeNullableValue(
    double? value, {
    double max = maxMacroGrams,
    int decimalPlaces = 1,
  }) {
    if (value == null || !value.isFinite || value < 0) return null;
    final clamped = value > max ? max : value;
    return roundToDecimalPlaces(clamped, decimalPlaces);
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

  /// 모든 영양 수치를 유효 범위(칼로리: 정수, 영양소: 소수점 첫째 자리)로 정제한 새 인스턴스 반환
  MealNutrition sanitized() {
    return MealNutrition(
      calories: sanitizeValue(calories, max: maxCalories, decimalPlaces: 0),
      carbs: sanitizeValue(carbs, max: maxMacroGrams, decimalPlaces: 1),
      sugar: sanitizeValue(sugar, max: maxMacroGrams, decimalPlaces: 1),
      protein: sanitizeValue(protein, max: maxMacroGrams, decimalPlaces: 1),
      fat: sanitizeValue(fat, max: maxMacroGrams, decimalPlaces: 1),
      saturatedFat:
          sanitizeValue(saturatedFat, max: maxMacroGrams, decimalPlaces: 1),
      transFat: sanitizeValue(transFat, max: maxMacroGrams, decimalPlaces: 1),
      sodium: sanitizeValue(sodium, max: maxMicroMg, decimalPlaces: 1),
      cholesterol:
          sanitizeValue(cholesterol, max: maxMicroMg, decimalPlaces: 1),
    );
  }

  /// 칼로리 및 8대 영양소 수치가 모두 동일한지 부동소수점 오차 범위 내에서 비교
  bool hasSameValues(MealNutrition other, {double epsilon = 1e-6}) {
    return (calories - other.calories).abs() <= epsilon &&
        (carbs - other.carbs).abs() <= epsilon &&
        (sugar - other.sugar).abs() <= epsilon &&
        (protein - other.protein).abs() <= epsilon &&
        (fat - other.fat).abs() <= epsilon &&
        (saturatedFat - other.saturatedFat).abs() <= epsilon &&
        (transFat - other.transFat).abs() <= epsilon &&
        (sodium - other.sodium).abs() <= epsilon &&
        (cholesterol - other.cholesterol).abs() <= epsilon;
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
    if (!value.isFinite) return '0';
    final tenths = (value * 10).round();
    if (tenths == 0) return '0';
    if (tenths % 10 == 0) {
      return (tenths ~/ 10).toString();
    }
    return (tenths / 10.0).toStringAsFixed(1);
  }

  static String formatNullableNumber(double? value) {
    if (value == null) return '';
    return formatNumber(value);
  }

  static String formatWithUnit(NutrientType type, double value) {
    return '${formatNumber(value)}${type.unit}';
  }

  static String formatTimeHm(DateTime time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
