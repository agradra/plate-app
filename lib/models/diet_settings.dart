import 'nutrient_type.dart';

/// 목표 달성 판정 상태 (허용/경고 오차율 기준)
enum DietGoalStatus {
  success,
  warning,
  fail,
}

/// 식단 영양소 측정/표시 모드 (간단: 칼로리·탄단지 / 상세: 전체 8개 영양소)
enum NutrientDisplayMode {
  simple,
  detailed,
}

/// 식단 설정 모델 (날짜별 스냅샷으로도 저장됨)
class DietSettings {
  DietSettings({
    this.targetCalories = 2000,
    this.carbsPercent = 50,
    this.proteinPercent = 33,
    this.fatPercent = 17,
    this.sugarPercentOfCarbs = 20,
    this.saturatedPercentOfFat = 30,
    this.transPercentOfFat = 5,
    this.tolerancePercent = 5,
    this.warningPercent = 10,
    this.resetHour = 4,
    this.resetMinute = 0,
    Set<NutrientType>? enabledNutrients,
  }) : enabledNutrients = Set<NutrientType>.unmodifiable(
          enabledNutrients ?? NutrientType.values.toSet(),
        );

  final int targetCalories;
  final int carbsPercent;
  final int proteinPercent;
  final int fatPercent;
  final int sugarPercentOfCarbs;
  final int saturatedPercentOfFat;
  final int transPercentOfFat;
  final int tolerancePercent;
  final int warningPercent;
  final int resetHour;
  final int resetMinute;
  final Set<NutrientType> enabledNutrients;

  static const Set<NutrientType> simpleNutrients = {
    NutrientType.carbs,
    NutrientType.protein,
    NutrientType.fat,
  };

  static final Set<NutrientType> detailedNutrients =
      Set<NutrientType>.unmodifiable(NutrientType.values.toSet());

  NutrientDisplayMode get nutrientDisplayMode {
    if (enabledNutrients.length == simpleNutrients.length &&
        enabledNutrients.containsAll(simpleNutrients)) {
      return NutrientDisplayMode.simple;
    }
    return NutrientDisplayMode.detailed;
  }

  double get targetCarbsGrams => (targetCalories * carbsPercent / 100.0) / 4.0;
  double get targetProteinGrams =>
      (targetCalories * proteinPercent / 100.0) / 4.0;
  double get targetFatGrams => (targetCalories * fatPercent / 100.0) / 9.0;

  double get targetSugarGrams =>
      targetCarbsGrams * sugarPercentOfCarbs / 100.0;
  double get targetSaturatedFatGrams =>
      targetFatGrams * saturatedPercentOfFat / 100.0;
  double get targetTransFatGrams =>
      targetFatGrams * transPercentOfFat / 100.0;

  double get targetSodiumMg => 2000.0;
  double get targetCholesterolMg => 300.0;

  double targetFor(NutrientType type) {
    switch (type) {
      case NutrientType.carbs:
        return targetCarbsGrams;
      case NutrientType.sugar:
        return targetSugarGrams;
      case NutrientType.protein:
        return targetProteinGrams;
      case NutrientType.fat:
        return targetFatGrams;
      case NutrientType.saturatedFat:
        return targetSaturatedFatGrams;
      case NutrientType.transFat:
        return targetTransFatGrams;
      case NutrientType.sodium:
        return targetSodiumMg;
      case NutrientType.cholesterol:
        return targetCholesterolMg;
    }
  }

  List<NutrientType> get enabledNutrientList =>
      NutrientType.values.where(isNutrientEnabled).toList();

  bool isNutrientEnabled(NutrientType type) => enabledNutrients.contains(type);

  /// 상한 초과 기준 상태 판정 (허용 오차율 이내: success, 경고 오차율 이내: warning, 초과: fail)
  DietGoalStatus evaluateUpperStatus(double actual, double target) {
    if (target <= 0) {
      return actual > 0 ? DietGoalStatus.fail : DietGoalStatus.success;
    }
    final toleranceLimit = target * (1.0 + tolerancePercent / 100.0);
    if (actual <= toleranceLimit) return DietGoalStatus.success;
    final warningLimit = target * (1.0 + warningPercent / 100.0);
    if (actual <= warningLimit) return DietGoalStatus.warning;
    return DietGoalStatus.fail;
  }

  /// 리셋 시간(기본 AM 04:00)을 반영해 논리적 날짜 문자열(`YYYY-MM-DD`)을 반환
  String resolveLogicalDate(DateTime dateTime) {
    final currentMinutes = dateTime.hour * 60 + dateTime.minute;
    final resetMinutes = resetHour * 60 + resetMinute;
    final adjusted = currentMinutes < resetMinutes
        ? DateTime(dateTime.year, dateTime.month, dateTime.day - 1)
        : dateTime;
    final y = adjusted.year.toString().padLeft(4, '0');
    final m = adjusted.month.toString().padLeft(2, '0');
    final d = adjusted.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// 실제 섭취량과 목표량 차이를 허용/경고 오차율(%)로 판정
  DietGoalStatus evaluateProgress(double actual, double target) {
    if (target <= 0) {
      return actual > 0 ? DietGoalStatus.fail : DietGoalStatus.success;
    }
    final diffPercent = ((actual - target).abs() / target) * 100.0;
    if (diffPercent <= tolerancePercent) return DietGoalStatus.success;
    if (diffPercent <= warningPercent) return DietGoalStatus.warning;
    return DietGoalStatus.fail;
  }

  static ({int carbs, int protein, int fat}) normalizeMacroRatios({
    required int carbs,
    required int protein,
    required int fat,
  }) {
    var c = carbs.clamp(0, 100);
    var p = protein.clamp(0, 100);
    var f = fat.clamp(0, 100);
    final sum = c + p + f;
    if (sum == 0) {
      return (carbs: 50, protein: 33, fat: 17);
    }
    if (sum != 100) {
      c = ((c / sum) * 100).round();
      p = ((p / sum) * 100).round();
      f = (100 - c - p).clamp(0, 100);
      if (c + p + f != 100) {
        c = (100 - p - f).clamp(0, 100);
      }
    }
    return (carbs: c, protein: p, fat: f);
  }

  DietSettings copyWith({
    int? targetCalories,
    int? carbsPercent,
    int? proteinPercent,
    int? fatPercent,
    int? sugarPercentOfCarbs,
    int? saturatedPercentOfFat,
    int? transPercentOfFat,
    int? tolerancePercent,
    int? warningPercent,
    int? resetHour,
    int? resetMinute,
    Set<NutrientType>? enabledNutrients,
  }) {
    return DietSettings(
      targetCalories: targetCalories ?? this.targetCalories,
      carbsPercent: carbsPercent ?? this.carbsPercent,
      proteinPercent: proteinPercent ?? this.proteinPercent,
      fatPercent: fatPercent ?? this.fatPercent,
      sugarPercentOfCarbs: sugarPercentOfCarbs ?? this.sugarPercentOfCarbs,
      saturatedPercentOfFat:
          saturatedPercentOfFat ?? this.saturatedPercentOfFat,
      transPercentOfFat: transPercentOfFat ?? this.transPercentOfFat,
      tolerancePercent: tolerancePercent ?? this.tolerancePercent,
      warningPercent: warningPercent ?? this.warningPercent,
      resetHour: resetHour ?? this.resetHour,
      resetMinute: resetMinute ?? this.resetMinute,
      enabledNutrients: enabledNutrients ?? this.enabledNutrients,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'targetCalories': targetCalories,
      'carbsPercent': carbsPercent,
      'proteinPercent': proteinPercent,
      'fatPercent': fatPercent,
      'sugarPercentOfCarbs': sugarPercentOfCarbs,
      'saturatedPercentOfFat': saturatedPercentOfFat,
      'transPercentOfFat': transPercentOfFat,
      'tolerancePercent': tolerancePercent,
      'warningPercent': warningPercent,
      'resetHour': resetHour,
      'resetMinute': resetMinute,
      'enabledNutrients': enabledNutrients.map((e) => e.name).toList(),
    };
  }

  factory DietSettings.fromJson(Map<String, dynamic> json) {
    final rawNutrients = json['enabledNutrients'];
    Set<NutrientType>? parsedNutrients;
    if (rawNutrients is List) {
      final filtered = rawNutrients
          .whereType<String>()
          .map(NutrientType.fromName)
          .whereType<NutrientType>()
          .toSet();
      if (filtered.isNotEmpty) {
        parsedNutrients = filtered;
      }
    }

    final warning = ((json['warningPercent'] as num?)?.toInt() ?? 10).clamp(0, 50);
    final tolerance =
        ((json['tolerancePercent'] as num?)?.toInt() ?? 5).clamp(0, warning);

    final saturated =
        ((json['saturatedPercentOfFat'] as num?)?.toInt() ?? 30).clamp(0, 100);
    final trans = ((json['transPercentOfFat'] as num?)?.toInt() ?? 5)
        .clamp(0, 100 - saturated);

    final macros = normalizeMacroRatios(
      carbs: (json['carbsPercent'] as num?)?.toInt() ?? 50,
      protein: (json['proteinPercent'] as num?)?.toInt() ?? 33,
      fat: (json['fatPercent'] as num?)?.toInt() ?? 17,
    );

    return DietSettings(
      targetCalories:
          ((json['targetCalories'] as num?)?.toInt() ?? 2000).clamp(100, 20000),
      carbsPercent: macros.carbs,
      proteinPercent: macros.protein,
      fatPercent: macros.fat,
      sugarPercentOfCarbs:
          ((json['sugarPercentOfCarbs'] as num?)?.toInt() ?? 20).clamp(0, 100),
      saturatedPercentOfFat: saturated,
      transPercentOfFat: trans,
      tolerancePercent: tolerance,
      warningPercent: warning,
      resetHour: ((json['resetHour'] as num?)?.toInt() ?? 4).clamp(0, 23),
      resetMinute: ((json['resetMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      enabledNutrients: parsedNutrients,
    ).sanitized();
  }

  /// 목표 칼로리·비율·허용 오차·리셋 시간 등 모든 설정값을 유효 범위로 정규화
  DietSettings sanitized() {
    final warning = warningPercent.clamp(0, 50);
    final tolerance = tolerancePercent.clamp(0, warning);
    final saturated = saturatedPercentOfFat.clamp(0, 100);
    final trans = transPercentOfFat.clamp(0, 100 - saturated);
    final macros = normalizeMacroRatios(
      carbs: carbsPercent,
      protein: proteinPercent,
      fat: fatPercent,
    );
    final nutrients =
        enabledNutrients.isEmpty ? detailedNutrients : enabledNutrients;

    return DietSettings(
      targetCalories: targetCalories.clamp(100, 20000),
      carbsPercent: macros.carbs,
      proteinPercent: macros.protein,
      fatPercent: macros.fat,
      sugarPercentOfCarbs: sugarPercentOfCarbs.clamp(0, 100),
      saturatedPercentOfFat: saturated,
      transPercentOfFat: trans,
      tolerancePercent: tolerance,
      warningPercent: warning,
      resetHour: resetHour.clamp(0, 23),
      resetMinute: resetMinute.clamp(0, 59),
      enabledNutrients: nutrients,
    );
  }
}
