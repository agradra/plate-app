import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/components/common/spring_range_slider.dart';
import 'package:plate_app/components/settings/nutrient_goal_settings_card.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/models/meal_nutrition.dart';
import 'package:plate_app/models/nutrient_type.dart';
import 'package:plate_app/services/diet_backup_service.dart';
import 'package:plate_app/services/preferences_service.dart';
import 'package:plate_app/state/diet_settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('기본 식단 설정은 칼로리 1900~2100 및 8대 영양소 최소/최대 범위를 가진다', () {
    final s = DietSettings();

    expect(s.minCalories, 1900);
    expect(s.maxCalories, 2100);
    expect(s.rangeFor(NutrientType.carbs).min, closeTo(237.5, 0.1));
    expect(s.rangeFor(NutrientType.carbs).max, closeTo(262.5, 0.1));
    expect(s.rangeFor(NutrientType.protein).min, closeTo(156.8, 0.1));
    expect(s.rangeFor(NutrientType.protein).max, closeTo(173.3, 0.1));
    expect(s.rangeFor(NutrientType.fat).min, closeTo(35.9, 0.1));
    expect(s.rangeFor(NutrientType.fat).max, closeTo(39.7, 0.1));
    expect(s.rangeFor(NutrientType.sodium).min, 0);
    expect(s.rangeFor(NutrientType.sodium).max, 2000);
    expect(s.resetHour, 4);
    expect(s.resetMinute, 0);
    expect(s.enabledNutrients.length, 8);
  });

  test('칼로리 우선 제한 및 퍼센트/프리셋 변환이 정확히 동작한다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final controller = DietSettingsController(preferences: prefs);

    // 2000~2000 단일값 칼로리 설정
    await controller.setCalorieRange(min: 2000, max: 2000, scaleMacros: false);
    await controller.applyMacroPreset(
      carbsPercent: 50,
      proteinPercent: 30,
      fatPercent: 20,
    );
    expect(controller.settings.rangeFor(NutrientType.carbs).max, 250.0);
    expect(controller.settings.rangeFor(NutrientType.protein).max, 150.0);
    expect(controller.settings.rangeFor(NutrientType.fat).max, closeTo(44.4, 0.1));

    // 탄수화물 min 여유를 확보한 뒤 퍼센트로 단백질 25%~35% 설정 (단일 기준 maxCalories=2000 -> 125~175g)
    await controller.setNutrientRange(NutrientType.carbs, min: 100);
    await controller.setNutrientRangeByPercent(
      NutrientType.protein,
      minPercent: 25,
      maxPercent: 35,
    );
    expect(controller.settings.rangeFor(NutrientType.protein).min, 125.0);
    expect(controller.settings.rangeFor(NutrientType.protein).max, 175.0);

    // 칼로리 우선 상한: 단백질 최대를 9999g로 입력해도 남은 칼로리 예산(내림)으로 제한됨
    final cap = controller.settings.maxAllowedGramsFor(NutrientType.protein);
    await controller.setNutrientRange(NutrientType.protein, max: 9999);
    expect(controller.settings.rangeFor(NutrientType.protein).max, cap);
  });

  test('교차 영양소 불변식·상한 내림·단일 퍼센트 기준·formatNumber 반올림이 정확하다', () {
    // 105 kcal / 9 = 11.666... -> 내림 11.6g (104.4 kcal <= 105 kcal)
    final small = DietSettings(
      minCalories: 0,
      maxCalories: 105,
      nutrientRanges: {
        NutrientType.carbs: const NutrientRange(min: 0, max: 0),
        NutrientType.protein: const NutrientRange(min: 0, max: 0),
        NutrientType.fat: const NutrientRange(min: 0, max: 10),
      },
    );
    expect(small.maxAllowedGramsFor(NutrientType.fat), 11.6);

    // sanitized()는 sum(macro.min * kpg) <= maxCalories 및 sat.min + trans.min <= fat.max 보장
    final overConstrained = DietSettings(
      minCalories: 1000,
      maxCalories: 1000,
      nutrientRanges: {
        NutrientType.carbs: const NutrientRange(min: 200, max: 250), // 800 kcal
        NutrientType.protein: const NutrientRange(min: 200, max: 250), // 800 kcal
        NutrientType.fat: const NutrientRange(min: 50, max: 100), // 450 kcal
        NutrientType.saturatedFat: const NutrientRange(min: 40, max: 60),
        NutrientType.transFat: const NutrientRange(min: 30, max: 50),
      },
    ).sanitized();
    expect(overConstrained.macroCalorieSum.minKcal, lessThanOrEqualTo(1000.0 + 1e-6));
    expect(
      overConstrained.rangeFor(NutrientType.saturatedFat).min +
          overConstrained.rangeFor(NutrientType.transFat).min,
      lessThanOrEqualTo(overConstrained.rangeFor(NutrientType.fat).max + 1e-6),
    );

    // percentBaseFor는 maxCalories/kpg 단일 기준
    final ranged = DietSettings(minCalories: 1000, maxCalories: 2000);
    expect(ranged.percentBaseFor(NutrientType.carbs), 500.0);

    // NutrientFormatter.formatNumber(.95)는 '1.0'이 아닌 '1'로 포맷
    expect(NutrientFormatter.formatNumber(0.95), '1');
    expect(NutrientFormatter.formatNumber(1.95), '2');
    expect(NutrientFormatter.formatNumber(2.95), '3');
    expect(NutrientFormatter.formatNumber(double.nan), '0');
  });

  test('리셋 시간(AM 04:00) 이전 기록은 전날 날짜로 귀속된다', () {
    final s = DietSettings(resetHour: 4, resetMinute: 0);

    expect(s.resolveLogicalDate(DateTime(2026, 12, 17, 3, 59)), '2026-12-16');
    expect(s.resolveLogicalDate(DateTime(2026, 12, 17, 4, 0)), '2026-12-17');
  });

  test('최소/최대 목표 범위 기준에 따라 under/inRange/over 상태를 올바르게 판정한다', () {
    const range = NutrientRange(min: 1900, max: 2100);
    final s = DietSettings(minCalories: 1900, maxCalories: 2100);

    expect(s.evaluateRange(1500, range), DietGoalStatus.under);
    expect(s.evaluateRange(1900, range), DietGoalStatus.inRange);
    expect(s.evaluateRange(2050, range), DietGoalStatus.inRange);
    expect(s.evaluateRange(2100, range), DietGoalStatus.inRange);
    expect(s.evaluateRange(2101, range), DietGoalStatus.over);

    // 상한선 전용(min=0)
    const upperOnly = NutrientRange(min: 0, max: 2000);
    expect(s.evaluateRange(0, upperOnly), DietGoalStatus.inRange);
    expect(s.evaluateRange(1800, upperOnly), DietGoalStatus.inRange);
    expect(s.evaluateRange(2001, upperOnly), DietGoalStatus.over);
  });

  test('레거시 JSON(targetCalories/tolerancePercent)은 무시하고 기본값으로 폴백한다', () async {
    final fallback = DietSettings.fromJson({
      'targetCalories': 3500,
      'tolerancePercent': 10,
      'carbsPercent': 40,
      'proteinPercent': 40,
      'fatPercent': 20,
      'resetHour': 5,
      'resetMinute': 30,
    });

    expect(fallback.minCalories, DietSettings.defaultMinCalories);
    expect(fallback.maxCalories, DietSettings.defaultMaxCalories);
    expect(fallback.resetHour, 5);
    expect(fallback.resetMinute, 30);

    const backup = DietBackupService();
    final legacyBackupResult = await backup.importJson(
      '{"schemaVersion":2,"currentSettings":{"minCalories":1900,"maxCalories":2100}}',
      includeDatabase: false,
      onRestoreSettings: (_) {},
    );
    expect(legacyBackupResult.success, isFalse);
  });

  test('표시 모드 전환 및 JSON 백업 내보내기/가져오기 왕복 복원이 동작한다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final controller = DietSettingsController(preferences: prefs);

    await controller.setCalorieRange(min: 2200, max: 2400);
    await controller.setNutrientDisplayMode(NutrientDisplayMode.simple);
    expect(controller.settings.isNutrientEnabled(NutrientType.sodium), isFalse);

    const backup = DietBackupService();
    final exported = await backup.exportJson(
      currentSettings: controller.settings,
      includeDatabase: false,
    );

    await controller.setCalorieRange(min: 1400, max: 1500);
    DietSettings? restored;
    final result = await backup.importJson(
      exported,
      includeDatabase: false,
      onRestoreSettings: (s) => restored = s,
    );

    expect(result.success, isTrue);
    expect(restored, isNotNull);
    expect(restored!.minCalories, 2200);
    expect(restored!.maxCalories, 2400);
    expect(restored!.isNutrientEnabled(NutrientType.sodium), isFalse);
  });

  test('간단/상세 표시 영양소 모드 전환 및 JSON 직렬화 왕복 복원이 동작한다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final controller = DietSettingsController(preferences: prefs);

    expect(controller.settings.nutrientDisplayMode, NutrientDisplayMode.detailed);
    expect(controller.settings.enabledNutrients.length, 8);

    await controller.setNutrientDisplayMode(NutrientDisplayMode.simple);
    expect(controller.settings.nutrientDisplayMode, NutrientDisplayMode.simple);
    expect(
      controller.settings.enabledNutrients,
      equals({NutrientType.carbs, NutrientType.protein, NutrientType.fat}),
    );

    final decoded = DietSettings.fromJson(controller.settings.toJson());
    expect(decoded.nutrientDisplayMode, NutrientDisplayMode.simple);
    expect(decoded.enabledNutrients.length, 3);

    await controller.setNutrientDisplayMode(NutrientDisplayMode.detailed);
    expect(controller.settings.nutrientDisplayMode, NutrientDisplayMode.detailed);
    expect(controller.settings.enabledNutrients.length, 8);
  });

  test('max==0 상한 판정, 빈 enabledNutrients 폴백, 논리 날짜 및 백업 v2 스키마가 안전하게 동작한다',
      () async {
    final s = DietSettings();
    expect(
      s.evaluateRange(10, const NutrientRange(min: 0, max: 0)),
      DietGoalStatus.over,
    );
    expect(
      s.evaluateRange(0, const NutrientRange(min: 0, max: 0)),
      DietGoalStatus.inRange,
    );
    expect(
      s.resolveLogicalDate(DateTime(2026, 3, 9, 2, 30)),
      '2026-03-08',
    );

    final decodedEmpty = DietSettings.fromJson({
      'enabledNutrients': <String>[],
    });
    expect(decodedEmpty.enabledNutrients.length, 8);

    const backup = DietBackupService();
    final exported = await backup.exportJson(
      currentSettings: s,
      includeDatabase: false,
    );
    expect(exported, contains('"schemaVersion": 3'));
    expect(exported, contains('"favoriteFolders"'));
  });

  test('DietSettings.fromJson은 손상된 문자열 타입 필드를 예외 없이 기본값으로 폴백한다', () {
    final parsed = DietSettings.fromJson({
      'minCalories': 'invalid',
      'maxCalories': double.nan,
      'resetHour': 'four',
      'resetMinute': double.infinity,
      'nutrientRanges': {
        'carbs': {'min': 'oops', 'max': 200},
      },
    });
    expect(parsed.minCalories, DietSettings.defaultMinCalories);
    expect(parsed.maxCalories, DietSettings.defaultMaxCalories);
    expect(parsed.resetHour, 4);
    expect(parsed.resetMinute, 0);
  });

  testWidgets('NutrientGoalSettingsCard의 나트륨·콜레스테롤 슬라이더 max는 4000/600이다',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final controller = DietSettingsController(preferences: prefs);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: NutrientGoalSettingsCard(controller: controller),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final sodiumSlider = tester.widget<SpringRangeSlider>(
      find.descendant(
        of: find.byKey(const ValueKey('nutrient_goal_row_sodium')),
        matching: find.byType(SpringRangeSlider),
      ),
    );
    final cholesterolSlider = tester.widget<SpringRangeSlider>(
      find.descendant(
        of: find.byKey(const ValueKey('nutrient_goal_row_cholesterol')),
        matching: find.byType(SpringRangeSlider),
      ),
    );

    expect(sodiumSlider.max, 4000.0);
    expect(cholesterolSlider.max, 600.0);
  });

  test('setNutrientRange(persist: false)는 하위 영양소와 상한을 즉시 갱신하고 저장은 persist: true 시 수행한다',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final controller = DietSettingsController(preferences: prefs);
    addTearDown(controller.dispose);

    // 먼저 탄수화물 범위를 넓혀 당류 max가 100 이상인 상태를 보장
    await controller.setNutrientRange(
      NutrientType.carbs,
      min: 50,
      max: 250,
      persist: true,
    );
    await controller.setNutrientRange(
      NutrientType.sugar,
      min: 0,
      max: 150,
      persist: true,
    );
    final rawBefore = prefs.getString(PreferenceKeys.dietSettingsJson);
    expect(controller.settings.rangeFor(NutrientType.sugar).max, 150.0);

    // persist: false 로 탄수화물 max를 100으로 축소 -> 메모리상 당류 max도 즉시 100으로 축소, 디스크 저장은 아직 안 됨
    await controller.setNutrientRange(
      NutrientType.carbs,
      min: 50,
      max: 100,
      persist: false,
    );
    expect(controller.settings.rangeFor(NutrientType.carbs).max, 100.0);
    expect(controller.settings.rangeFor(NutrientType.sugar).max, 100.0);
    expect(prefs.getString(PreferenceKeys.dietSettingsJson), rawBefore);

    // persist: true 호출 시 변경분이 디스크에 저장됨
    await controller.setNutrientRange(
      NutrientType.carbs,
      min: 50,
      max: 100,
      persist: true,
    );
    final reloaded = DietSettingsController(preferences: prefs);
    addTearDown(reloaded.dispose);
    expect(reloaded.settings.rangeFor(NutrientType.carbs).max, 100.0);
    expect(reloaded.settings.rangeFor(NutrientType.sugar).max, 100.0);
  });
}
