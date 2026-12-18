import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../models/diet_settings.dart';
import '../services/app_services.dart';
import '../services/preferences_service.dart';
import 'safe_change_notifier.dart';

/// 식단 설정 상태 관리 및 유효성(비율 합 100%, 오차율 불변식 등) + 영속화 컨트롤러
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

  DietSettings get settings => _settings;

  DietSettings _loadInitial() {
    final raw = _preferences?.getString(PreferenceKeys.dietSettingsJson);
    if (raw == null || raw.isEmpty) return DietSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return DietSettings.fromJson(decoded);
      }
    } catch (_) {
      // 손상된 JSON 시 기본 설정으로 복구
    }
    return DietSettings();
  }

  Future<void> _commit(DietSettings next) async {
    _settings = next;
    safeNotify();
    await _preferences?.setString(
      PreferenceKeys.dietSettingsJson,
      jsonEncode(next.toJson()),
    );
  }

  Future<void> setTargetCalories(int calories) {
    final clamped = calories.clamp(100, 20000);
    if (clamped == _settings.targetCalories) return Future.value();
    return _commit(_settings.copyWith(targetCalories: clamped));
  }

  /// 탄/단/지 비율을 합계 100%로 정규화해 저장
  Future<void> setMacroRatios({
    required int carbs,
    required int protein,
    required int fat,
  }) {
    final normalized = DietSettings.normalizeMacroRatios(
      carbs: carbs,
      protein: protein,
      fat: fat,
    );

    if (normalized.carbs == _settings.carbsPercent &&
        normalized.protein == _settings.proteinPercent &&
        normalized.fat == _settings.fatPercent) {
      return Future.value();
    }

    return _commit(
      _settings.copyWith(
        carbsPercent: normalized.carbs,
        proteinPercent: normalized.protein,
        fatPercent: normalized.fat,
      ),
    );
  }

  /// 기본 3:2:1 (50% / 33% / 17%) 비율로 초기화
  Future<void> resetMacroRatiosToDefault() {
    return setMacroRatios(carbs: 50, protein: 33, fat: 17);
  }

  Future<void> setSugarRatio(int percent) {
    final clamped = percent.clamp(0, 100);
    if (clamped == _settings.sugarPercentOfCarbs) return Future.value();
    return _commit(_settings.copyWith(sugarPercentOfCarbs: clamped));
  }

  Future<void> setFatSubRatios({int? saturated, int? trans}) {
    var sat = (saturated ?? _settings.saturatedPercentOfFat).clamp(0, 100);
    var tr = (trans ?? _settings.transPercentOfFat).clamp(0, 100);

    // 포화지방 + 트랜스지방 합은 100%를 초과할 수 없음
    if (sat + tr > 100) {
      if (saturated != null && trans == null) {
        tr = 100 - sat;
      } else if (trans != null && saturated == null) {
        sat = 100 - tr;
      } else {
        tr = 100 - sat;
      }
    }

    if (sat == _settings.saturatedPercentOfFat &&
        tr == _settings.transPercentOfFat) {
      return Future.value();
    }

    return _commit(
      _settings.copyWith(
        saturatedPercentOfFat: sat,
        transPercentOfFat: tr,
      ),
    );
  }

  /// 허용 오차율 설정 (0~50%, 절대 경고 오차율을 초과할 수 없음)
  Future<void> setTolerancePercent(int percent) {
    final clamped = percent.clamp(0, 50);
    final capped = clamped > _settings.warningPercent
        ? _settings.warningPercent
        : clamped;
    if (capped == _settings.tolerancePercent) return Future.value();
    return _commit(_settings.copyWith(tolerancePercent: capped));
  }

  /// 경고 오차율 설정 (0~50%, 허용 오차율보다 작아지면 허용 오차율도 함께 낮춤)
  Future<void> setWarningPercent(int percent) {
    final clamped = percent.clamp(0, 50);
    final nextTolerance = _settings.tolerancePercent > clamped
        ? clamped
        : _settings.tolerancePercent;
    if (clamped == _settings.warningPercent &&
        nextTolerance == _settings.tolerancePercent) {
      return Future.value();
    }
    return _commit(
      _settings.copyWith(
        warningPercent: clamped,
        tolerancePercent: nextTolerance,
      ),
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

  Future<void> replaceSettings(DietSettings next) {
    return _commit(next.sanitized());
  }
}
