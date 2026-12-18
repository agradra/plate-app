import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/components/common/spring_dropdown.dart';
import 'package:plate_app/components/diet/diet_progress_header.dart';
import 'package:plate_app/components/settings/macro_ratio_bar.dart';
import 'package:plate_app/components/settings/target_calories_card.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/models/nutrient_type.dart';
import 'package:plate_app/services/preferences_service.dart';
import 'package:plate_app/state/diet_settings_controller.dart';
import 'package:plate_app/theme/app_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DietSettings.fromJson은 합계가 100이 아닌 탄단지 비율을 자동 정규화한다', () {
    final normalized = DietSettings.fromJson({
      'carbsPercent': 60,
      'proteinPercent': 60,
      'fatPercent': 60,
    });
    expect(
      normalized.carbsPercent +
          normalized.proteinPercent +
          normalized.fatPercent,
      100,
    );

    final zeroFallback = DietSettings.fromJson({
      'carbsPercent': 0,
      'proteinPercent': 0,
      'fatPercent': 0,
    });
    expect(zeroFallback.carbsPercent, 50);
    expect(zeroFallback.proteinPercent, 33);
    expect(zeroFallback.fatPercent, 17);
  });

  testWidgets('MacroRatioBar는 극단 비율(지방 96%)에서도 드래그 시 크래시 없이 동작한다',
      (tester) async {
    var settings = DietSettings(
      carbsPercent: 2,
      proteinPercent: 2,
      fatPercent: 96,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: MacroRatioBar(
                  settings: settings,
                  onChangeMacroRatios: ({
                    required int carbs,
                    required int protein,
                    required int fat,
                  }) {
                    setState(() {
                      settings = settings.copyWith(
                        carbsPercent: carbs,
                        proteinPercent: protein,
                        fatPercent: fat,
                      );
                    });
                  },
                  onResetMacroRatios: () {},
                  onChangeSugarRatio: (_) {},
                  onChangeFatSubRatios: ({int? saturated, int? trans}) {},
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 핸들 2를 먼저 오른쪽으로 이동한 뒤 핸들 1 드래그 -> ArgumentError 없이 정상 동작
    await tester.drag(
      find.byKey(const Key('macro_handle_protein_fat')),
      const Offset(120, 0),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('macro_handle_carbs_protein')),
      const Offset(40, 0),
    );
    await tester.pumpAndSettle();

    expect(
      settings.carbsPercent + settings.proteinPercent + settings.fatPercent,
      100,
    );
  });

  testWidgets('TargetCaloriesCard는 입력창 포커스 중에도 +100/-100 버튼이 즉시 숫자를 갱신한다',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final controller = DietSettingsController(preferences: prefs);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: TargetCaloriesCard(controller: controller),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 입력창에 포커스 부여
    await tester.tap(find.byKey(const Key('target_calories_input')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('calories_plus_100')));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(
      find.byKey(const Key('target_calories_input')),
    );
    expect(controller.settings.targetCalories, 2100);
    expect(field.controller?.text, '2100');
  });

  testWidgets('DietProgressHeader는 허용·경고 오차율 구간에 따라 warning/danger 색상을 표시한다',
      (tester) async {
    final settings = DietSettings(
      targetCalories: 2000,
      tolerancePercent: 5,
      warningPercent: 10,
    );

    // 2,150 kcal (+7.5% -> warning 구간)
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DietProgressHeader(
            settings: settings,
            totalCalories: 2150,
            nutrientTotals: const <NutrientType, double>{},
            scrollOffset: 0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final warningText = tester.widget<Text>(find.text('2,150'));
    expect(warningText.style?.color, AppColors.warning);

    // 2,300 kcal (+15% -> fail/danger 구간)
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DietProgressHeader(
            settings: settings,
            totalCalories: 2300,
            nutrientTotals: const <NutrientType, double>{},
            scrollOffset: 0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final dangerText = tester.widget<Text>(find.text('2,300'));
    expect(dangerText.style?.color, AppColors.danger);
  });

  testWidgets('SpringDropdown은 메뉴 열기·항목 선택·외부 탭 닫기를 정상 처리한다',
      (tester) async {
    var selected = 'a';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: SpringDropdown<String>(
                  key: const Key('test_spring_dd'),
                  value: selected,
                  options: const [
                    SpringDropdownOption(
                      value: 'a',
                      label: '옵션 A',
                      itemKey: Key('dd_opt_a'),
                    ),
                    SpringDropdownOption(
                      value: 'b',
                      label: '옵션 B',
                      itemKey: Key('dd_opt_b'),
                    ),
                  ],
                  onSelect: (v) => setState(() => selected = v),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('test_spring_dd')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dd_opt_b')), findsOneWidget);

    await tester.tap(find.byKey(const Key('dd_opt_b')));
    await tester.pumpAndSettle();
    expect(selected, 'b');
    expect(find.byKey(const Key('dd_opt_b')), findsNothing);
  });
}
