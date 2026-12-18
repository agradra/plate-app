import 'package:flutter_test/flutter_test.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/models/nutrient_type.dart';
import 'package:plate_app/services/diet_backup_service.dart';
import 'package:plate_app/services/preferences_service.dart';
import 'package:plate_app/state/diet_settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('기본 식단 설정은 3:2:1 비율(50/33/17), 오차율 5%/10%, 리셋 AM 4시, 8개 영양소 활성이다',
      () {
    final s = DietSettings();

    expect(s.targetCalories, 2000);
    expect(s.carbsPercent, 50);
    expect(s.proteinPercent, 33);
    expect(s.fatPercent, 17);
    expect(s.targetCarbsGrams, closeTo(250.0, 0.01));
    expect(s.targetProteinGrams, closeTo(165.0, 0.01));
    expect(s.targetFatGrams, closeTo(37.77, 0.05));
    expect(s.tolerancePercent, 5);
    expect(s.warningPercent, 10);
    expect(s.resetHour, 4);
    expect(s.resetMinute, 0);
    expect(s.enabledNutrients.length, 8);
  });

  test('허용 오차율은 절대 경고 오차율을 넘지 못하고 0~50% 범위로 제한된다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final controller = DietSettingsController(preferences: prefs);

    // 허용 오차율(기본 5%)을 현재 경고 오차율(10%) 이상으로 올리려 하면 10%로 제한
    await controller.setTolerancePercent(25);
    expect(controller.settings.tolerancePercent, 10);

    // 경고 오차율을 60%로 올리면 50%로 제한
    await controller.setWarningPercent(60);
    expect(controller.settings.warningPercent, 50);

    // 이제 허용 오차율을 30%까지 올릴 수 있음
    await controller.setTolerancePercent(30);
    expect(controller.settings.tolerancePercent, 30);

    // 경고 오차율을 15%로 내리면 허용 오차율도 15%로 함께 내려감
    await controller.setWarningPercent(15);
    expect(controller.settings.warningPercent, 15);
    expect(controller.settings.tolerancePercent, 15);
  });

  test('포화지방 + 트랜스지방 비율 합은 100%를 넘지 않는다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final controller = DietSettingsController(preferences: prefs);

    await controller.setFatSubRatios(saturated: 80, trans: 30);
    expect(controller.settings.saturatedPercentOfFat, 80);
    expect(controller.settings.transPercentOfFat, 20);
  });

  test('리셋 시간(AM 04:00) 이전 기록은 전날 날짜로 귀속된다', () {
    final s = DietSettings(resetHour: 4, resetMinute: 0);

    expect(s.resolveLogicalDate(DateTime(2026, 12, 17, 3, 59)), '2026-12-16');
    expect(s.resolveLogicalDate(DateTime(2026, 12, 17, 4, 0)), '2026-12-17');
  });

  test('오차율 기준에 따라 성공/조심/실패 상태를 올바르게 판정한다', () {
    final s = DietSettings(tolerancePercent: 5, warningPercent: 10);

    expect(s.evaluateProgress(2080, 2000), DietGoalStatus.success); // 4%
    expect(s.evaluateProgress(2160, 2000), DietGoalStatus.warning); // 8%
    expect(s.evaluateProgress(2300, 2000), DietGoalStatus.fail); // 15%
  });

  test('표시 모드 전환 및 JSON 백업 내보내기/가져오기 왕복 복원이 동작한다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final controller = DietSettingsController(preferences: prefs);

    await controller.setTargetCalories(2400);
    await controller.setNutrientDisplayMode(NutrientDisplayMode.simple);
    expect(controller.settings.isNutrientEnabled(NutrientType.sodium), isFalse);

    const backup = DietBackupService();
    final exported = await backup.exportJson(
      currentSettings: controller.settings,
      includeDatabase: false,
    );

    await controller.setTargetCalories(1500);
    DietSettings? restored;
    final result = await backup.importJson(
      exported,
      includeDatabase: false,
      onRestoreSettings: (s) => restored = s,
    );

    expect(result.success, isTrue);
    expect(restored, isNotNull);
    expect(restored!.targetCalories, 2400);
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

  test('target==0 상한 판정, 빈 enabledNutrients 폴백, 논리 날짜 및 백업 v2 스키마가 안전하게 동작한다',
      () async {
    final s = DietSettings();
    expect(s.evaluateUpperStatus(10, 0), DietGoalStatus.fail);
    expect(s.evaluateUpperStatus(0, 0), DietGoalStatus.success);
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
    expect(exported, contains('"schemaVersion": 2'));
    expect(exported, contains('"favoriteFolders"'));
  });
}
