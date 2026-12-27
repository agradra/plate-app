import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'meal_nutrition.dart';
import 'nutrient_type.dart';

/// 목표 범위 달성 판정 상태 (최소 목표치 미만 / 목표 범위 내 / 최대 목표치 초과)
enum DietGoalStatus {
  under,
  inRange,
  over,
}

/// 식단 영양소 측정/표시 모드 (간단: 칼로리·탄단지 / 상세: 전체 8개 영양소)
enum NutrientDisplayMode {
  simple,
  detailed,
}

/// 영양소·칼로리의 최소/최대 목표 범위 값 객체
class NutrientRange {
  const NutrientRange({
    required this.min,
    required this.max,
  });

  final double min;
  final double max;

  /// 최소 목표치가 0 이하이면 상한선 전용(`0 ~ max`) 범위로 취급
  bool get isUpperLimitOnly => min <= 0;

  static int _quantize(double v) => v.isFinite ? (v * 1000).round() : v.hashCode;

  NutrientRange sanitized({
    required double maxCap,
    int decimalPlaces = 1,
  }) {
    final safeMaxCap = maxCap.isFinite && maxCap >= 0 ? maxCap : 0.0;
    final rawMax = max.isFinite ? max : 0.0;
    final safeMax = MealNutrition.floorToDecimalPlaces(
      rawMax.clamp(0.0, safeMaxCap),
      decimalPlaces,
    );
    final rawMin = min.isFinite ? min : 0.0;
    final safeMin = MealNutrition.roundToDecimalPlaces(
      rawMin.clamp(0.0, safeMax),
      decimalPlaces,
    );
    return NutrientRange(min: safeMin, max: safeMax);
  }

  Map<String, dynamic> toJson() => {
        'min': min,
        'max': max,
      };

  static double? _tryParseDouble(dynamic v) =>
      v is num && v.isFinite ? v.toDouble() : null;

  factory NutrientRange.fromJson(
    dynamic json, {
    required NutrientRange fallback,
  }) {
    if (json is Map) {
      final rawMin = _tryParseDouble(json['min']);
      final rawMax = _tryParseDouble(json['max']);
      if (rawMin != null && rawMax != null) {
        return NutrientRange(min: rawMin, max: rawMax);
      }
    }
    return fallback;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NutrientRange &&
        _quantize(other.min) == _quantize(min) &&
        _quantize(other.max) == _quantize(max);
  }

  @override
  int get hashCode => Object.hash(_quantize(min), _quantize(max));
}

/// 식단 설정 모델 (칼로리 및 8대 영양소별 최소/최대 목표 범위 저장, 날짜별 스냅샷)
class DietSettings {
  DietSettings({
    this.minCalories = defaultMinCalories,
    this.maxCalories = defaultMaxCalories,
    Map<NutrientType, NutrientRange>? nutrientRanges,
    this.resetHour = 4,
    this.resetMinute = 0,
    Set<NutrientType>? enabledNutrients,
  })  : nutrientRanges = Map<NutrientType, NutrientRange>.unmodifiable(
          _fillMissingRanges(
            nutrientRanges ??
                defaultRangesForCalories(
                  minCal: minCalories,
                  maxCal: maxCalories,
                ),
            minCal: minCalories,
            maxCal: maxCalories,
          ),
        ),
        enabledNutrients = Set<NutrientType>.unmodifiable(
          enabledNutrients ?? NutrientType.values.toSet(),
        ),
        enabledNutrientList = List<NutrientType>.unmodifiable(
          NutrientType.values.where(
            (enabledNutrients ?? NutrientType.values.toSet()).contains,
          ),
        );

  final int minCalories;
  final int maxCalories;
  final Map<NutrientType, NutrientRange> nutrientRanges;
  final int resetHour;
  final int resetMinute;
  final Set<NutrientType> enabledNutrients;
  final List<NutrientType> enabledNutrientList;

  static const int minCaloriesLimit = 100;
  static const int maxCaloriesLimit = 9999;
  static const int defaultMinCalories = 1900;
  static const int defaultMaxCalories = 2100;
  static const int defaultSugarPercentOfCarbs = 20;
  static const int defaultSaturatedPercentOfFat = 30;
  static const int defaultTransPercentOfFat = 5;
  static const double defaultSodiumMax = 2000.0;
  static const double defaultCholesterolMax = 300.0;

  static const Set<NutrientType> simpleNutrients = {
    NutrientType.carbs,
    NutrientType.protein,
    NutrientType.fat,
  };

  static final Set<NutrientType> detailedNutrients =
      Set<NutrientType>.unmodifiable(NutrientType.values.toSet());

  static double kcalPerGram(NutrientType type) {
    switch (type) {
      case NutrientType.carbs:
      case NutrientType.protein:
        return 4.0;
      case NutrientType.fat:
        return 9.0;
      case NutrientType.sugar:
      case NutrientType.saturatedFat:
      case NutrientType.transFat:
      case NutrientType.sodium:
      case NutrientType.cholesterol:
        return 0.0;
    }
  }

  /// 칼로리 최소/최대 기준 기본 비율(탄50 · 단33 · 지17%)로 8대 영양소 범위 생성
  static Map<NutrientType, NutrientRange> defaultRangesForCalories({
    required int minCal,
    required int maxCal,
    int carbsPercent = 50,
    int proteinPercent = 33,
    int fatPercent = 17,
    int sugarPercentOfCarbs = defaultSugarPercentOfCarbs,
    int saturatedPercentOfFat = defaultSaturatedPercentOfFat,
    int transPercentOfFat = defaultTransPercentOfFat,
    double sodiumMax = defaultSodiumMax,
    double cholesterolMax = defaultCholesterolMax,
  }) {
    final safeMaxCal = maxCal.clamp(minCaloriesLimit, maxCaloriesLimit);
    final safeMinCal = minCal.clamp(0, safeMaxCal);

    final cMin =
        MealNutrition.roundToDecimalPlaces((safeMinCal * carbsPercent / 100.0) / 4.0, 1);
    final cMax =
        MealNutrition.roundToDecimalPlaces((safeMaxCal * carbsPercent / 100.0) / 4.0, 1);
    final pMin =
        MealNutrition.roundToDecimalPlaces((safeMinCal * proteinPercent / 100.0) / 4.0, 1);
    final pMax =
        MealNutrition.roundToDecimalPlaces((safeMaxCal * proteinPercent / 100.0) / 4.0, 1);
    final fMin =
        MealNutrition.roundToDecimalPlaces((safeMinCal * fatPercent / 100.0) / 9.0, 1);
    final fMax =
        MealNutrition.roundToDecimalPlaces((safeMaxCal * fatPercent / 100.0) / 9.0, 1);

    return {
      NutrientType.carbs: NutrientRange(min: cMin, max: cMax),
      NutrientType.protein: NutrientRange(min: pMin, max: pMax),
      NutrientType.fat: NutrientRange(min: fMin, max: fMax),
      NutrientType.sugar: NutrientRange(
        min: 0,
        max: MealNutrition.roundToDecimalPlaces(
          cMax * sugarPercentOfCarbs / 100.0,
          1,
        ),
      ),
      NutrientType.saturatedFat: NutrientRange(
        min: 0,
        max: MealNutrition.roundToDecimalPlaces(
          fMax * saturatedPercentOfFat / 100.0,
          1,
        ),
      ),
      NutrientType.transFat: NutrientRange(
        min: 0,
        max: MealNutrition.roundToDecimalPlaces(
          fMax * transPercentOfFat / 100.0,
          1,
        ),
      ),
      NutrientType.sodium: NutrientRange(
        min: 0,
        max: MealNutrition.roundToDecimalPlaces(sodiumMax, 1),
      ),
      NutrientType.cholesterol: NutrientRange(
        min: 0,
        max: MealNutrition.roundToDecimalPlaces(cholesterolMax, 1),
      ),
    };
  }

  static Map<NutrientType, NutrientRange> _fillMissingRanges(
    Map<NutrientType, NutrientRange> input, {
    required int minCal,
    required int maxCal,
  }) {
    if (input.length == NutrientType.values.length &&
        NutrientType.values.every(input.containsKey)) {
      return input;
    }
    final defaults = defaultRangesForCalories(minCal: minCal, maxCal: maxCal);
    return {
      for (final type in NutrientType.values)
        type: input[type] ?? defaults[type]!,
    };
  }

  NutrientDisplayMode get nutrientDisplayMode {
    if (enabledNutrients.length == simpleNutrients.length &&
        enabledNutrients.containsAll(simpleNutrients)) {
      return NutrientDisplayMode.simple;
    }
    return NutrientDisplayMode.detailed;
  }

  NutrientRange get calorieRange => NutrientRange(
        min: minCalories.toDouble(),
        max: maxCalories.toDouble(),
      );

  NutrientRange rangeFor(NutrientType type) =>
      nutrientRanges[type] ?? const NutrientRange(min: 0, max: 0);

  /// 칼로리 우선 제한에 따라 해당 영양소의 최대 허용량(g 또는 mg)을 계산 (상한 초과 방지를 위해 내림)
  double maxAllowedGramsFor(NutrientType type) {
    switch (type) {
      case NutrientType.carbs:
      case NutrientType.protein:
      case NutrientType.fat:
        final kpg = kcalPerGram(type);
        if (kpg <= 0) return MealNutrition.maxMacroGrams;
        double otherMinKcal = 0.0;
        for (final other in simpleNutrients) {
          if (other == type) continue;
          otherMinKcal += rangeFor(other).min * kcalPerGram(other);
        }
        final remaining = math.max(0.0, maxCalories - otherMinKcal);
        return MealNutrition.floorToDecimalPlaces(remaining / kpg, 1);
      case NutrientType.sugar:
        return MealNutrition.floorToDecimalPlaces(
          rangeFor(NutrientType.carbs).max,
          1,
        );
      case NutrientType.saturatedFat:
        final fatMax = rangeFor(NutrientType.fat).max;
        final transMin = rangeFor(NutrientType.transFat).min;
        return MealNutrition.floorToDecimalPlaces(
          math.max(0.0, fatMax - transMin),
          1,
        );
      case NutrientType.transFat:
        final fatMax = rangeFor(NutrientType.fat).max;
        final satMin = rangeFor(NutrientType.saturatedFat).min;
        return MealNutrition.floorToDecimalPlaces(
          math.max(0.0, fatMax - satMin),
          1,
        );
      case NutrientType.sodium:
      case NutrientType.cholesterol:
        return MealNutrition.maxMicroMg;
    }
  }

  /// 퍼센트 입력 지원 여부 (칼로리 매크로는 목표 칼로리 대비 %, 하위 영양소는 부모 max > 0일 때 대비 %)
  bool supportsPercentInput(NutrientType type) {
    if (type.hasCalories) return true;
    final parent = type.parent;
    return parent != null && rangeFor(parent).max > 0;
  }

  /// 퍼센트 기준 단일 분모 (칼로리 매크로는 maxCalories/kpg, 하위 영양소는 부모 max)
  double percentBaseFor(NutrientType type) {
    if (type.hasCalories) {
      final kpg = kcalPerGram(type);
      return kpg > 0 ? maxCalories / kpg : 0.0;
    }
    final parent = type.parent;
    if (parent != null) {
      return math.max(0.0, rangeFor(parent).max);
    }
    return 0.0;
  }

  /// 현재 탄·단·지 최소/최대 합산 칼로리
  ({double minKcal, double maxKcal}) get macroCalorieSum {
    final c = rangeFor(NutrientType.carbs);
    final p = rangeFor(NutrientType.protein);
    final f = rangeFor(NutrientType.fat);
    return (
      minKcal: c.min * 4.0 + p.min * 4.0 + f.min * 9.0,
      maxKcal: c.max * 4.0 + p.max * 4.0 + f.max * 9.0,
    );
  }

  bool isNutrientEnabled(NutrientType type) => enabledNutrients.contains(type);

  /// 최소/최대 목표 범위 판정
  DietGoalStatus evaluateRange(double actual, NutrientRange range) {
    if (!actual.isFinite) return DietGoalStatus.inRange;
    if (range.max <= 0) {
      return actual > 1e-6 ? DietGoalStatus.over : DietGoalStatus.inRange;
    }
    if (actual > range.max + 1e-6) {
      return DietGoalStatus.over;
    }
    if (range.min > 0 && actual + 1e-6 < range.min) {
      return DietGoalStatus.under;
    }
    return DietGoalStatus.inRange;
  }

  /// 범위를 간결한 문자열로 포맷 (`237.5~262.5g`, 상한선 전용 `52.5g`, 단일값 `200g`)
  static String formatRange(
    NutrientRange range,
    String unit, {
    bool integerOnly = false,
  }) {
    String fmt(double v) => integerOnly
        ? NutrientFormatter.formatComma(v.isFinite ? v.round() : 0)
        : NutrientFormatter.formatNumber(v);
    final maxStr = fmt(range.max);
    if (range.min <= 0) {
      return '$maxStr$unit';
    }
    final minStr = fmt(range.min);
    if (minStr == maxStr) {
      return '$maxStr$unit';
    }
    return '$minStr~$maxStr$unit';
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

  DietSettings copyWith({
    int? minCalories,
    int? maxCalories,
    Map<NutrientType, NutrientRange>? nutrientRanges,
    int? resetHour,
    int? resetMinute,
    Set<NutrientType>? enabledNutrients,
  }) {
    return DietSettings(
      minCalories: minCalories ?? this.minCalories,
      maxCalories: maxCalories ?? this.maxCalories,
      nutrientRanges: nutrientRanges ?? this.nutrientRanges,
      resetHour: resetHour ?? this.resetHour,
      resetMinute: resetMinute ?? this.resetMinute,
      enabledNutrients: enabledNutrients ?? this.enabledNutrients,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'minCalories': minCalories,
      'maxCalories': maxCalories,
      'nutrientRanges': {
        for (final type in NutrientType.values)
          type.name: rangeFor(type).toJson(),
      },
      'resetHour': resetHour,
      'resetMinute': resetMinute,
      'enabledNutrients': enabledNutrients.map((e) => e.name).toList(),
    };
  }

  static int? _tryParseInt(dynamic v) =>
      v is num && v.isFinite ? v.toInt() : null;

  /// 신규 스키마(`minCalories`, `maxCalories`, `nutrientRanges`)만 파싱. 누락/손상 필드는 기본값으로 폴백.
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

    final maxCal = _tryParseInt(json['maxCalories']) ?? defaultMaxCalories;
    final minCal = _tryParseInt(json['minCalories']) ?? defaultMinCalories;
    final defaults = defaultRangesForCalories(minCal: minCal, maxCal: maxCal);
    final rawRanges = json['nutrientRanges'];
    final parsedRanges = <NutrientType, NutrientRange>{
      for (final type in NutrientType.values)
        type: rawRanges is Map
            ? NutrientRange.fromJson(
                rawRanges[type.name],
                fallback: defaults[type]!,
              )
            : defaults[type]!,
    };

    return DietSettings(
      minCalories: minCal,
      maxCalories: maxCal,
      nutrientRanges: parsedRanges,
      resetHour: _tryParseInt(json['resetHour']) ?? 4,
      resetMinute: _tryParseInt(json['resetMinute']) ?? 0,
      enabledNutrients: parsedNutrients,
    ).sanitized();
  }

  /// 모든 설정값을 유효 범위 및 교차 영양소 제약(칼로리 우선, 부모-자식/형제 합산)으로 정규화
  DietSettings sanitized() {
    final safeMaxCal = maxCalories.clamp(minCaloriesLimit, maxCaloriesLimit);
    final safeMinCal = minCalories.clamp(0, safeMaxCal);

    final next = <NutrientType, NutrientRange>{};

    // 1. 칼로리 매크로(탄·단·지): 1차 개별 범위 정규화
    for (final macro in simpleNutrients) {
      final cap = MealNutrition.floorToDecimalPlaces(
        safeMaxCal / kcalPerGram(macro),
        1,
      );
      next[macro] = rangeFor(macro).sanitized(maxCap: cap, decimalPlaces: 1);
    }

    // 1-a. 탄·단·지 min 칼로리 합이 maxCalories를 넘으면 비례 축소 (내림)
    final macroMinSum = next[NutrientType.carbs]!.min * 4.0 +
        next[NutrientType.protein]!.min * 4.0 +
        next[NutrientType.fat]!.min * 9.0;
    if (macroMinSum > safeMaxCal + 1e-6 && macroMinSum > 0) {
      final scale = safeMaxCal / macroMinSum;
      for (final macro in simpleNutrients) {
        final cur = next[macro]!;
        final scaledMin = MealNutrition.floorToDecimalPlaces(cur.min * scale, 1);
        next[macro] = NutrientRange(min: scaledMin, max: cur.max);
      }
    }

    // 1-b. 각 매크로 max가 (maxCalories - 다른 매크로 min 칼로리)를 넘지 않도록 재클램프
    for (final macro in simpleNutrients) {
      final kpg = kcalPerGram(macro);
      double otherMinKcal = 0.0;
      for (final other in simpleNutrients) {
        if (other == macro) continue;
        otherMinKcal += next[other]!.min * kcalPerGram(other);
      }
      final cap = MealNutrition.floorToDecimalPlaces(
        math.max(0.0, safeMaxCal - otherMinKcal) / kpg,
        1,
      );
      final cur = next[macro]!;
      final safeMax =
          MealNutrition.floorToDecimalPlaces(cur.max.clamp(0.0, cap), 1);
      final safeMin =
          MealNutrition.roundToDecimalPlaces(cur.min.clamp(0.0, safeMax), 1);
      next[macro] = NutrientRange(min: safeMin, max: safeMax);
    }

    // 2. 하위 영양소(당류 <= 탄수화물 max, 포화+트랜스 <= 지방 max)
    next[NutrientType.sugar] = rangeFor(NutrientType.sugar)
        .sanitized(maxCap: next[NutrientType.carbs]!.max, decimalPlaces: 1);
    final fatMax = next[NutrientType.fat]!.max;
    var sat = rangeFor(NutrientType.saturatedFat).sanitized(
      maxCap: fatMax,
      decimalPlaces: 1,
    );
    var trans = rangeFor(NutrientType.transFat).sanitized(
      maxCap: fatMax,
      decimalPlaces: 1,
    );
    final subMinSum = sat.min + trans.min;
    if (subMinSum > fatMax + 1e-6 && subMinSum > 0) {
      final scale = fatMax / subMinSum;
      sat = NutrientRange(
        min: MealNutrition.floorToDecimalPlaces(sat.min * scale, 1),
        max: sat.max,
      );
      trans = NutrientRange(
        min: MealNutrition.floorToDecimalPlaces(trans.min * scale, 1),
        max: trans.max,
      );
    }
    final satMaxCap =
        MealNutrition.floorToDecimalPlaces(math.max(0.0, fatMax - trans.min), 1);
    final transMaxCap =
        MealNutrition.floorToDecimalPlaces(math.max(0.0, fatMax - sat.min), 1);
    sat = sat.sanitized(maxCap: satMaxCap, decimalPlaces: 1);
    trans = trans.sanitized(maxCap: transMaxCap, decimalPlaces: 1);
    next[NutrientType.saturatedFat] = sat;
    next[NutrientType.transFat] = trans;

    // 3. 미량 영양소(나트륨·콜레스테롤)
    next[NutrientType.sodium] = rangeFor(NutrientType.sodium)
        .sanitized(maxCap: MealNutrition.maxMicroMg, decimalPlaces: 1);
    next[NutrientType.cholesterol] = rangeFor(NutrientType.cholesterol)
        .sanitized(maxCap: MealNutrition.maxMicroMg, decimalPlaces: 1);

    final nutrients =
        enabledNutrients.isEmpty ? detailedNutrients : enabledNutrients;

    return DietSettings(
      minCalories: safeMinCal,
      maxCalories: safeMaxCal,
      nutrientRanges: next,
      resetHour: resetHour.clamp(0, 23),
      resetMinute: resetMinute.clamp(0, 59),
      enabledNutrients: nutrients,
    );
  }

  /// JSON 문자열을 안전하게 파싱해 `DietSettings`로 복원 (실패 시 `null`)
  static DietSettings? tryParseJson(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return DietSettings.fromJson(decoded);
      }
    } catch (_) {
      // 호출부에서 기본값/경고 처리
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DietSettings &&
        other.minCalories == minCalories &&
        other.maxCalories == maxCalories &&
        mapEquals(other.nutrientRanges, nutrientRanges) &&
        other.resetHour == resetHour &&
        other.resetMinute == resetMinute &&
        setEquals(other.enabledNutrients, enabledNutrients);
  }

  @override
  int get hashCode => Object.hash(
        minCalories,
        maxCalories,
        Object.hashAll(
          NutrientType.values.map((t) => Object.hash(t, nutrientRanges[t])),
        ),
        resetHour,
        resetMinute,
        Object.hashAllUnordered(enabledNutrients),
      );
}
