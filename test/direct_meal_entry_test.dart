import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/app.dart';
import 'package:plate_app/components/common/plate_toast.dart';
import 'package:plate_app/components/diet/direct_meal_entry_popup.dart';
import 'package:plate_app/components/diet/meal_entry_card.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/models/nutrient_type.dart';

void main() {
  testWidgets('직접 입력 팝업에서 탄단지 입력 시 칼로리가 자동 계산되고 저장 시 식단 탭에 표시된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // + 버튼 -> 연필(직접 입력) 버튼 클릭
    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_meal')));
    await tester.pumpAndSettle();

    expect(find.text('직접 입력'), findsOneWidget);

    // 탄수화물 50, 단백질 30, 지방 10 입력 -> 50*4 + 30*4 + 10*9 = 410 kcal 자동 계산
    await tester.enterText(
      find.byKey(const Key('meal_nutrient_carbs')),
      '50',
    );
    await tester.enterText(
      find.byKey(const Key('meal_nutrient_protein')),
      '30',
    );
    await tester.enterText(
      find.byKey(const Key('meal_nutrient_fat')),
      '10',
    );
    await tester.pump();

    final caloriesField = tester.widget<TextField>(
      find.byKey(const Key('meal_calories_input')),
    );
    expect(caloriesField.controller!.text, '410');

    // 음식 이름 입력 후 저장하기
    await tester.enterText(
      find.byKey(const Key('meal_name_input')),
      '닭가슴살 도시락',
    );
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    // 팝업이 닫히고 식단 탭 목록에 저장된 식단 표시
    expect(find.text('식단 직접 입력'), findsNothing);
    expect(find.text('닭가슴살 도시락'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MealBlockCard),
        matching: find.text('410'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(MealBlockCard),
        matching: find.text('kcal'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('설정에서 비활성화한 영양소는 직접 입력 팝업에 나타나지 않는다', (tester) async {
    final settings = DietSettings(
      enabledNutrients: {
        NutrientType.carbs,
        NutrientType.protein,
        NutrientType.fat,
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DirectMealEntryPopup(
            settings: settings,
            onSubmit: (_) async {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('meal_nutrient_carbs')), findsOneWidget);
    expect(find.byKey(const Key('meal_nutrient_protein')), findsOneWidget);
    expect(find.byKey(const Key('meal_nutrient_fat')), findsOneWidget);

    expect(find.byKey(const Key('meal_nutrient_sodium')), findsNothing);
    expect(find.byKey(const Key('meal_nutrient_sugar')), findsNothing);
    expect(find.byKey(const Key('meal_nutrient_cholesterol')), findsNothing);
  });

  testWidgets('키보드가 올라온 상태에서 트랜스지방 입력창에 포커스해도 저장 버튼 위에 표시된다', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: DirectMealEntryPopup(
            settings: DietSettings(
              enabledNutrients: NutrientType.values.toSet(),
            ),
            submitLabel: '수정 완료',
            onSubmit: (_) async {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final transFatFinder = find.byKey(const Key('meal_nutrient_transFat'));
    await tester.ensureVisible(transFatFinder);
    await tester.pumpAndSettle();

    // 트랜스지방 입력창 탭 + 키보드 올라옴(viewInsets.bottom = 300)
    await tester.tap(transFatFinder);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();

    final fieldRect = tester.getRect(transFatFinder);
    final submitBtnRect = tester.getRect(find.byKey(const Key('meal_submit_btn')));
    expect(fieldRect.bottom, lessThanOrEqualTo(submitBtnRect.top));
  });
}
