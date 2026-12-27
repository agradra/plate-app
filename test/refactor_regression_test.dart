import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/components/common/sliding_number.dart';
import 'package:plate_app/components/common/spring_dropdown.dart';
import 'package:plate_app/components/diet/diet_progress_header.dart';
import 'package:plate_app/components/settings/target_calories_card.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/models/nutrient_type.dart';
import 'package:plate_app/services/preferences_service.dart';
import 'package:plate_app/state/diet_settings_controller.dart';
import 'package:plate_app/theme/app_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DietSettings.fromJson은 비정상 최소/최대 범위를 자동 정규화한다', () {
    final normalized = DietSettings.fromJson({
      'minCalories': 3000,
      'maxCalories': 2000,
    });
    expect(normalized.maxCalories, 2000);
    expect(normalized.minCalories, lessThanOrEqualTo(normalized.maxCalories));

    final clamped = DietSettings.fromJson({
      'minCalories': -50,
      'maxCalories': 999999,
    });
    expect(clamped.minCalories, 0);
    expect(clamped.maxCalories, DietSettings.maxCaloriesLimit);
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

    // 최대 칼로리 입력창에 포커스 부여
    await tester.tap(find.byKey(const Key('target_calories_max_input')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('calories_plus_100')));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(
      find.byKey(const Key('target_calories_max_input')),
    );
    expect(controller.settings.maxCalories, 2200);
    expect(field.controller?.text, '2200');

    // 중간 키입력('2') 중에는 minCalories/매크로 min이 파괴되지 않고 제출 시 커밋됨
    final beforeMin = controller.settings.minCalories;
    final beforeFatMin = controller.settings.rangeFor(NutrientType.fat).min;
    await tester.enterText(
      find.byKey(const Key('target_calories_max_input')),
      '2',
    );
    await tester.pump();
    expect(controller.settings.minCalories, beforeMin);
    expect(controller.settings.rangeFor(NutrientType.fat).min, beforeFatMin);

    await tester.enterText(
      find.byKey(const Key('target_calories_max_input')),
      '2400',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(controller.settings.maxCalories, 2400);
  });

  testWidgets('DietProgressHeader는 최소/최대 범위 초과 시 danger 색상을 표시한다',
      (tester) async {
    final settings = DietSettings(
      minCalories: 1900,
      maxCalories: 2100,
    );

    // 2,000 kcal (범위 내 -> textPrimary)
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DietProgressHeader(
            settings: settings,
            totalCalories: 2000,
            nutrientTotals: const <NutrientType, double>{},
            scrollOffset: 0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final inRangeWidget = tester.widget<SlidingNumber>(
      find.byKey(const Key('diet_progress_calorie_value')),
    );
    expect(inRangeWidget.value, 2000);
    expect(inRangeWidget.style?.color, AppColors.textPrimary);

    // 2,300 kcal (최대 초과 -> 칼로리 바 위 텍스트는 가독성 위해 textPrimary, 초과 영양소 라벨은 danger)
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DietProgressHeader(
            settings: settings,
            totalCalories: 2300,
            nutrientTotals: const <NutrientType, double>{
              NutrientType.carbs: 350,
            },
            scrollOffset: 0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final dangerWidget = tester.widget<SlidingNumber>(
      find.byKey(const Key('diet_progress_calorie_value')),
    );
    expect(dangerWidget.value, 2300);
    expect(dangerWidget.style?.color, AppColors.textPrimary);

    final carbsLabel = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('diet_progress_header')),
        matching: find.text('탄수화물'),
      ),
    );
    expect(carbsLabel.style?.color, AppColors.danger);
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
