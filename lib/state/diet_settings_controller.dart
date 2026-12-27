import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/diet_settings.dart';
import '../models/meal_nutrition.dart';
import '../models/nutrient_type.dart';
import '../services/app_services.dart';
import '../services/preferences_service.dart';
import 'safe_change_notifier.dart';

/// 식단 설정 상태 관리 및 칼로리 우선 범위 제약 + 영속화 컨트롤러
class DietSettingsController extends ChangeNotifier with SafeChangeNotifier {
  DietSettingsController({PreferencesService? preferences})
      : _preferences = preferences ??
            (AppServices.isInitialized
                ? AppServices.instance.preferences
                : null) {
    _settings = _loadInitial();
  }

  final PreferencesService? _preferences;
  late DietSettings _settings;
  bool _isBulkReplacing = false;
  bool _hasUnpersistedChanges = false;

  DietSettings get settings => _settings;

  /// 백업 복원·초기화 진행 중 여부 (외부 `syncLiveSettings` 레이스 차단용)
  bool get isBulkReplacing => _isBulkReplacing;

  static double _round1(double v) => MealNutrition.roundToDecimalPlaces(v, 1);

  DietSettings _loadInitial() {
    final raw = _preferences?.getString(PreferenceKeys.dietSettingsJson);
    return DietSettings.tryParseJson(raw) ?? DietSettings();
  }

  Future<void> _commit(DietSettings next, {bool persist = true}) async {
    final sanitized = next.sanitized();
    final changed = sanitized != _settings;
    if (changed) {
      _settings = sanitized;
      safeNotify();
    }
    if (!persist) {
      if (changed) _hasUnpersistedChanges = true;
      return;
    }
    if (!changed && !_hasUnpersistedChanges) return;
    _hasUnpersistedChanges = false;
    await _preferences?.setString(
      PreferenceKeys.dietSettingsJson,
      jsonEncode(sanitized.toJson()),
    );
  }

  /// 칼로리 최소/최대 범위 변경 (scaleMacros=true 시 탄·단·지 및 하위 영양소를 비례 스케일)
  Future<void> setCalorieRange({
    int? min,
    int? max,
    bool scaleMacros = true,
  }) {
    final nextMax = (max ?? _settings.maxCalories)
        .clamp(DietSettings.minCaloriesLimit, DietSettings.maxCaloriesLimit);
    final nextMin = (min ?? _settings.minCalories).clamp(0, nextMax);

    if (!scaleMacros) {
      return _commit(
        _settings.copyWith(minCalories: nextMin, maxCalories: nextMax),
      );
    }

    final prevMax = _settings.maxCalories;
    final prevMin = _settings.minCalories;
    final maxScale = prevMax > 0 ? nextMax / prevMax : 1.0;
    final minScale = prevMin > 0
        ? (nextMin > 0 ? nextMin / prevMin : 0.0)
        : 0.0;
    final targetMinRatio = nextMax > 0 ? nextMin / nextMax : 0.0;

    final nextRanges = Map<NutrientType, NutrientRange>.from(
      _settings.nutrientRanges,
    );

    for (final type in DietSettings.simpleNutrients) {
      final cur = _settings.rangeFor(type);
      final scaledMax = _round1(cur.max * maxScale);
      final double scaledMin;
      if (cur.min <= 0) {
        scaledMin = 0.0;
      } else if (prevMin <= 0 && nextMin > 0) {
        scaledMin = _round1((scaledMax * targetMinRatio).clamp(0.0, scaledMax));
      } else {
        scaledMin = _round1((cur.min * minScale).clamp(0.0, scaledMax));
      }
      nextRanges[type] = NutrientRange(min: scaledMin, max: scaledMax);
    }

    // 하위 영양소도 부모 max 변화에 비례해 조정
    final oldCarbsMax = _settings.rangeFor(NutrientType.carbs).max;
    final newCarbsMax = nextRanges[NutrientType.carbs]!.max;
    if (oldCarbsMax > 0) {
      final sugarScale = newCarbsMax / oldCarbsMax;
      final curSugar = _settings.rangeFor(NutrientType.sugar);
      nextRanges[NutrientType.sugar] = NutrientRange(
        min: _round1(curSugar.min * sugarScale),
        max: _round1(curSugar.max * sugarScale),
      );
    }
    final oldFatMax = _settings.rangeFor(NutrientType.fat).max;
    final newFatMax = nextRanges[NutrientType.fat]!.max;
    if (oldFatMax > 0) {
      final fatScale = newFatMax / oldFatMax;
      for (final sub in [NutrientType.saturatedFat, NutrientType.transFat]) {
        final cur = _settings.rangeFor(sub);
        nextRanges[sub] = NutrientRange(
          min: _round1(cur.min * fatScale),
          max: _round1(cur.max * fatScale),
        );
      }
    }

    return _commit(
      _settings.copyWith(
        minCalories: nextMin,
        maxCalories: nextMax,
        nutrientRanges: nextRanges,
      ),
    );
  }

  /// 특정 영양소의 최소/최대 목표치 설정 (칼로리 우선 상한 & 부모-자식/형제 불변식 적용)
  /// - [persist]가 false면 메모리 상태만 즉시 갱신해 드래그 중 실시간 연동을 지원하고 디스크 저장은 지연한다.
  Future<void> setNutrientRange(
    NutrientType type, {
    double? min,
    double? max,
    bool persist = true,
  }) {
    if ((min != null && !min.isFinite) || (max != null && !max.isFinite)) {
      return Future.value();
    }
    final current = _settings.rangeFor(type);
    final cap = _settings.maxAllowedGramsFor(type);

    final rawMax = max ?? current.max;
    var nextMax = MealNutrition.floorToDecimalPlaces(rawMax.clamp(0.0, cap), 1);
    var nextMin = _round1((min ?? current.min).clamp(0.0, cap));

    if (min != null && max == null && nextMin > nextMax) {
      nextMax = nextMin;
    } else if (nextMin > nextMax) {
      nextMin = nextMax;
    }

    final nextRanges = Map<NutrientType, NutrientRange>.from(
      _settings.nutrientRanges,
    );
    nextRanges[type] = NutrientRange(min: nextMin, max: nextMax);

    return _commit(
      _settings.copyWith(nutrientRanges: nextRanges),
      persist: persist,
    );
  }

  Future<void> setResetTime({required int hour, int minute = 0}) {
    final h = hour.clamp(0, 23);
    final m = minute.clamp(0, 59);
    if (h == _settings.resetHour && m == _settings.resetMinute) {
      return Future.value();
    }
    return _commit(_settings.copyWith(resetHour: h, resetMinute: m));
  }

  Future<void> setNutrientDisplayMode(NutrientDisplayMode mode) {
    final nextNutrients = mode == NutrientDisplayMode.simple
        ? DietSettings.simpleNutrients
        : DietSettings.detailedNutrients;
    if (_settings.enabledNutrients.length == nextNutrients.length &&
        _settings.enabledNutrients.containsAll(nextNutrients)) {
      return Future.value();
    }
    return _commit(_settings.copyWith(enabledNutrients: nextNutrients));
  }

  Future<void> replaceSettings(DietSettings next) async {
    _isBulkReplacing = true;
    try {
      await _commit(next.sanitized());
    } finally {
      _isBulkReplacing = false;
    }
  }

  /// 식단 목표·리셋 시간·표시 모드를 기본값으로 초기화하고 저장소에도 강제 덮어쓰기
  Future<void> resetToDefault() async {
    _isBulkReplacing = true;
    try {
      final defaults = DietSettings().sanitized();
      _hasUnpersistedChanges = false;
      _settings = defaults;
      safeNotify();
      await _preferences?.setString(
        PreferenceKeys.dietSettingsJson,
        jsonEncode(defaults.toJson()),
      );
    } finally {
      _isBulkReplacing = false;
    }
  }

  /// 현재 칼로리 범위 기준 기본 영양소 목표로 초기화
  Future<void> resetNutrientRanges() {
    final defaults = DietSettings(
      minCalories: _settings.minCalories,
      maxCalories: _settings.maxCalories,
    ).sanitized();
    return _commit(_settings.copyWith(nutrientRanges: defaults.nutrientRanges));
  }

  /// 현재 영양소 목표가 현재 칼로리 범위 기준 기본값과 다른지 여부
  bool get hasCustomNutrientRanges {
    final defaults = DietSettings(
      minCalories: _settings.minCalories,
      maxCalories: _settings.maxCalories,
    ).sanitized();
    for (final type in NutrientType.values) {
      if (_settings.rangeFor(type) != defaults.rangeFor(type)) return true;
    }
    return false;
  }
}
