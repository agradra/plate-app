import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/app.dart';
import 'package:plate_app/components/common/icons/utensils_crossed_icon.dart';
import 'package:plate_app/components/common/plate_toast.dart';
import 'package:plate_app/components/diet/diet_progress_header.dart';
import 'package:plate_app/components/diet/meal_entry_card.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/models/meal_entry.dart';
import 'package:plate_app/models/meal_nutrition.dart';
import 'package:plate_app/state/diet_log_controller.dart';
import 'package:plate_app/state/diet_settings_controller.dart';
import 'package:plate_app/tabs/diet_tab.dart';
import 'package:plate_app/theme/app_colors.dart';
import 'package:plate_app/theme/app_spacing.dart';

Future<void> _addMealViaDirectEntry(
  WidgetTester tester, {
  required String name,
  required String carbs,
  required String protein,
  required String fat,
}) async {
  addTearDown(PlateToast.reset);

  await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('gooey_action_meal')));
  await tester.pumpAndSettle();

  await tester.enterText(find.byKey(const Key('meal_name_input')), name);
  await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), carbs);
  await tester.enterText(
      find.byKey(const Key('meal_nutrient_protein')), protein);
  await tester.enterText(find.byKey(const Key('meal_nutrient_fat')), fat);
  await tester.tap(find.byKey(const Key('meal_submit_btn')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('상단 목표 진행률 그래프가 식단 추가 시 갱신되고 최신 식단이 위에 배치된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('diet_progress_header')), findsOneWidget);
    expect(find.byKey(const Key('diet_empty_state')), findsOneWidget);
    expect(find.byType(UtensilsCrossedIcon), findsOneWidget);
    expect(find.text('기록된 식단이 없습니다'), findsOneWidget);
    expect(find.text('0'), findsWidgets);
    expect(find.text('/ 2,000 kcal'), findsOneWidget);

    await _addMealViaDirectEntry(
      tester,
      name: '아침 식사',
      carbs: '50',
      protein: '30',
      fat: '10',
    );
    expect(find.byKey(const Key('diet_empty_state')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('diet_progress_header')),
        matching: find.text('410'),
      ),
      findsOneWidget,
    );

    await _addMealViaDirectEntry(
      tester,
      name: '점심 식사',
      carbs: '40',
      protein: '30',
      fat: '10',
    );
    // 410 + 370 = 780 kcal
    expect(find.text('780'), findsOneWidget);

    // 최신 식단(점심)이 과거 식단(아침)보다 위쪽에 위치
    final lunchRect = tester.getRect(find.text('점심 식사'));
    final breakfastRect = tester.getRect(find.text('아침 식사'));
    expect(lunchRect.top, lessThan(breakfastRect.top));
  });

  testWidgets('식단 목록을 아래로 스크롤하면 상단 그래프 위젯의 세로 크기가 작아지고 고정된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    for (var i = 1; i <= 8; i++) {
      await _addMealViaDirectEntry(
        tester,
        name: '식사 $i',
        carbs: '20',
        protein: '15',
        fat: '5',
      );
    }

    expect(find.byType(AnimatedMealEntryCard), findsWidgets);

    final headerFinder = find.byKey(const Key('diet_progress_header'));
    final headerRectBefore = tester.getRect(headerFinder);
    final expandedHeight = headerRectBefore.height;
    final calorieBarFinder = find.byKey(const Key('diet_progress_calorie_bar'));
    final calorieBarHeightBefore = tester.getRect(calorieBarFinder).height;
    final lowerFinder = find.byKey(const Key('diet_progress_lower_tiers'));
    final lowerRectBefore = tester.getRect(lowerFinder);

    // 그래프 위젯 외곽은 배경(background)과 동일하고 식단 카드(surface)와 구분됨
    final headerColor = (tester.widget<Container>(headerFinder).decoration!
            as BoxDecoration)
        .color;
    final cardColor = (tester
            .widget<Container>(
              find
                  .descendant(
                    of: find.byType(AnimatedMealEntryCard).first,
                    matching: find.byType(Container),
                  )
                  .first,
            )
            .decoration! as BoxDecoration)
        .color;
    expect(headerColor, AppColors.background);
    expect(cardColor, AppColors.surface);
    expect(headerColor, isNot(equals(cardColor)));
    expect(find.byKey(const Key('diet_progress_calorie_shadow')), findsNothing);

    // 중간 스크롤 시 하위 블럭이 작아지며 칼로리 바 뒤(위쪽)로 이동하고 투명도가 감소함
    await tester.drag(
      find.byKey(const Key('diet_scroll_view')),
      const Offset(0, -60),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('diet_progress_calorie_shadow')), findsOneWidget);

    expect(lowerFinder, findsOneWidget);
    final lowerRectMid = tester.getRect(lowerFinder);
    final lowerOpacityMid = tester.widget<Opacity>(lowerFinder).opacity;
    expect(lowerRectMid.top, lessThan(lowerRectBefore.top));
    expect(lowerRectMid.width, lessThan(lowerRectBefore.width));
    expect(lowerOpacityMid, lessThan(1.0));
    expect(lowerOpacityMid, greaterThan(0.0));

    await tester.drag(
      find.byKey(const Key('diet_scroll_view')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();

    final headerRectAfter = tester.getRect(headerFinder);
    final calorieBarHeightAfter = tester.getRect(calorieBarFinder).height;
    expect(headerRectAfter.height, lessThan(expandedHeight));
    expect(calorieBarHeightAfter, lessThan(calorieBarHeightBefore));
    expect(headerRectAfter.top, closeTo(headerRectBefore.top, 0.5));
    expect(headerFinder, findsOneWidget);
  });

  testWidgets('표시 영양소를 간단 모드로 바꾸면 칼로리·탄단지만 표시되고 상세 모드에서는 전체가 표시된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 이미 식단이 기록된 상태에서도 표시 영양소 변경이 즉시 반영되는지 확인하기 위해 식단 1건 추가
    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_meal')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meal_name_input')), '테스트 식단');
    await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '50');
    await tester.enterText(find.byKey(const Key('meal_nutrient_sugar')), '10');
    await tester.enterText(find.byKey(const Key('meal_nutrient_protein')), '30');
    await tester.enterText(find.byKey(const Key('meal_nutrient_fat')), '10');
    await tester.enterText(find.byKey(const Key('meal_nutrient_sodium')), '500');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    final headerFinder = find.byKey(const Key('diet_progress_header'));
    for (final label in ['탄수화물', '단백질', '지방', '당류', '포화지방', '트랜스지방', '나트륨', '콜레스테롤']) {
      expect(
        find.descendant(of: headerFinder, matching: find.text(label)),
        findsOneWidget,
      );
    }

    // 설정 탭으로 이동해 간단 모드로 전환
    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nutrient_mode_simple')));
    await tester.pumpAndSettle();

    // 식단 탭으로 돌아오면 칼로리·탄단지만 표시되고 나머지 5개는 숨겨짐
    await tester.tap(find.byKey(const Key('nav_tab_diet')));
    await tester.pumpAndSettle();
    for (final label in ['탄수화물', '단백질', '지방']) {
      expect(
        find.descendant(of: headerFinder, matching: find.text(label)),
        findsOneWidget,
      );
    }
    for (final hidden in ['당류', '포화지방', '트랜스지방', '나트륨', '콜레스테롤']) {
      expect(
        find.descendant(of: headerFinder, matching: find.text(hidden)),
        findsNothing,
      );
    }

    // 다시 설정 탭에서 상세 모드로 전환하면 전체 영양소가 다시 표시됨
    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nutrient_mode_detailed')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_tab_diet')));
    await tester.pumpAndSettle();
    for (final label in ['탄수화물', '단백질', '지방', '당류', '포화지방', '트랜스지방', '나트륨', '콜레스테롤']) {
      expect(
        find.descendant(of: headerFinder, matching: find.text(label)),
        findsOneWidget,
      );
    }
  });

  testWidgets('허용 오차율을 초과하면 해당 영역 텍스트가 빨간색(danger)으로 바뀐다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 300*4 + 200*4 + 50*9 = 2450 kcal (목표 2,000 + 허용 5% = 2,100 초과)
    await _addMealViaDirectEntry(
      tester,
      name: '고칼로리 식단',
      carbs: '300',
      protein: '200',
      fat: '50',
    );

    final headerFinder = find.byKey(const Key('diet_progress_header'));
    final calText = tester.widget<Text>(
      find.descendant(of: headerFinder, matching: find.text('2,450')),
    );
    expect(calText.style?.color, AppColors.danger);
  });

  testWidgets('식단 카드를 우측으로 스와이프하면 식단에 추가되고 좌측으로 스와이프하면 삭제된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    await _addMealViaDirectEntry(
      tester,
      name: '점심 도시락',
      carbs: '50',
      protein: '30',
      fat: '10',
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('diet_progress_header')),
        matching: find.text('410'),
      ),
      findsOneWidget,
    );
    expect(find.byType(AnimatedMealEntryCard), findsOneWidget);

    // 우측 스와이프 -> 식단에 추가 (410 + 410 = 820 kcal, 카드 2개)
    await tester.drag(find.byType(AnimatedMealEntryCard).first, const Offset(200, 0));
    await tester.pumpAndSettle();

    expect(find.byType(AnimatedMealEntryCard), findsNWidgets(2));
    expect(find.text('820'), findsOneWidget);

    // 좌측 스와이프 -> 1개 삭제 (410 kcal, 카드 1개)
    await tester.drag(find.byType(AnimatedMealEntryCard).first, const Offset(-250, 0));
    await tester.pumpAndSettle();

    expect(find.byType(AnimatedMealEntryCard), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('diet_progress_header')),
        matching: find.text('410'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('식단 카드를 탭하면 편집·삭제·즐겨찾기 추가·식단에 추가 팝업이 열리고 각 동작이 수행된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    await _addMealViaDirectEntry(
      tester,
      name: '닭가슴살 볼',
      carbs: '50',
      protein: '30',
      fat: '10',
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('diet_progress_header')),
        matching: find.text('410'),
      ),
      findsOneWidget,
    );

    // 1. 카드 탭 -> 4개 액션 버튼 확인 및 위로 드래그 시 전체화면 미확장 확인
    await tester.tap(find.byType(AnimatedMealEntryCard).first);
    await tester.pumpAndSettle();

    final initialSheetHeight =
        tester.getSize(find.byKey(const Key('plate_popup_sheet'))).height;
    expect(initialSheetHeight, greaterThanOrEqualTo(310.0));
    await tester.drag(
      find.byKey(const Key('plate_popup_drag_area')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const Key('plate_popup_sheet'))).height,
      initialSheetHeight,
    );

    expect(find.byKey(const Key('meal_action_nutrition_table')), findsOneWidget);
    expect(find.byKey(const Key('meal_action_time')), findsOneWidget);
    expect(find.byKey(const Key('meal_action_edit')), findsOneWidget);
    expect(find.byKey(const Key('meal_action_delete')), findsOneWidget);
    expect(find.byKey(const Key('meal_action_favorite')), findsOneWidget);
    expect(find.byKey(const Key('meal_action_add_diet')), findsOneWidget);

    // 2. 식단에 추가 -> 410 + 410 = 820 kcal
    await tester.tap(find.byKey(const Key('meal_action_add_diet')));
    await tester.pumpAndSettle();
    expect(find.text('820'), findsOneWidget);

    // 3. 다시 카드 탭 -> 즐겨찾기 추가
    await tester.tap(find.byType(AnimatedMealEntryCard).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('meal_action_favorite')));
    await tester.pumpAndSettle();
    expect(find.text('즐겨찾기에 추가했습니다'), findsOneWidget);

    // 4. 다시 카드 탭 -> 삭제
    await tester.tap(find.byType(AnimatedMealEntryCard).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('meal_action_delete')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('diet_progress_header')),
        matching: find.text('410'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('간단 모드에서는 입력폼과 영양정보 표의 각 칸이 가로 전체 폭 1열로 배치된다', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 간단 모드로 전환
    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nutrient_mode_simple')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_tab_diet')));
    await tester.pumpAndSettle();

    // 1. 직접 입력 팝업에서 탄·단·지가 가로 전체 폭 1열로 세로 배치됨을 확인
    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_meal')));
    await tester.pumpAndSettle();

    final carbsFieldRect =
        tester.getRect(find.byKey(const Key('meal_nutrient_carbs')));
    final proteinFieldRect =
        tester.getRect(find.byKey(const Key('meal_nutrient_protein')));
    final fatFieldRect =
        tester.getRect(find.byKey(const Key('meal_nutrient_fat')));

    expect(carbsFieldRect.width, greaterThan(280));
    expect(carbsFieldRect.width, closeTo(proteinFieldRect.width, 0.5));
    expect(proteinFieldRect.top, greaterThan(carbsFieldRect.bottom));
    expect(fatFieldRect.top, greaterThan(proteinFieldRect.bottom));

    await tester.enterText(find.byKey(const Key('meal_name_input')), '간단 식단');
    await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '40');
    await tester.enterText(find.byKey(const Key('meal_nutrient_protein')), '25');
    await tester.enterText(find.byKey(const Key('meal_nutrient_fat')), '10');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    // 2. 식단 카드 클릭 -> 영양정보 표에서도 탄·단·지가 1열로 세로 배치됨을 확인
    await tester.tap(find.byType(AnimatedMealEntryCard).first);
    await tester.pumpAndSettle();

    final tableFinder = find.byKey(const Key('meal_action_nutrition_table'));
    expect(tableFinder, findsOneWidget);

    final tableCarbsRect = tester.getRect(
      find.descendant(of: tableFinder, matching: find.text('탄수화물')),
    );
    final tableProteinRect = tester.getRect(
      find.descendant(of: tableFinder, matching: find.text('단백질')),
    );
    final tableFatRect = tester.getRect(
      find.descendant(of: tableFinder, matching: find.text('지방')),
    );

    expect(tableProteinRect.top, greaterThan(tableCarbsRect.bottom));
    expect(tableFatRect.top, greaterThan(tableProteinRect.bottom));
  });

  test('식단 카드 탄단지 바 비율은 무게가 아닌 일일 목표치 대비 점유율의 상대 비율로 계산된다', () {
    // 2000 kcal, 50/33/17 -> 목표: 탄 250g, 단 165g, 지 ~37.78g
    final settings = DietSettings();
    final entry = MealEntry(
      id: 'm1',
      date: '2026-12-17',
      name: '테스트',
      calories: 500,
      carbs: 25, // 25 / 250 = 0.10
      protein: 33, // 33 / 165 = 0.20
      fat: settings.targetFatGrams * 0.30, // 0.30
      loggedAt: DateTime(2026, 12, 17, 12, 0),
    );

    final ratios = MealBlockCard.computeMacroBarRatios(
      nutrition: entry.nutrition,
      settings: settings,
    );

    // 합 = 0.10 + 0.20 + 0.30 = 0.60 -> 상대 비율: 1/6, 2/6, 3/6
    expect(ratios.carbs, closeTo(1 / 6, 0.001));
    expect(ratios.protein, closeTo(2 / 6, 0.001));
    expect(ratios.fat, closeTo(3 / 6, 0.001));
  });

  testWidgets('식단 카드는 왼쪽에 원형 탄단지 링과 칼로리를 배치하고, 오른쪽에 이름과 메모를 배치한다',
      (tester) async {
    final settings = DietSettings();
    final withMemo = MealEntry(
      id: 'with_memo',
      date: '2026-12-17',
      name: '아침 식사',
      calories: 500,
      carbs: 25, // 점유율 0.10
      protein: 33, // 점유율 0.20
      fat: settings.targetFatGrams * 0.30, // 점유율 0.30
      memo: '점심 전 간식 포함',
      loggedAt: DateTime(2026, 12, 17, 9, 0),
    );
    final withoutMemo = MealEntry(
      id: 'without_memo',
      date: '2026-12-17',
      name: '저녁 식사',
      calories: 500,
      carbs: 25,
      protein: 33,
      fat: settings.targetFatGrams * 0.30,
      loggedAt: DateTime(2026, 12, 17, 19, 0),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedMealEntryCard(
                  key: const Key('card_with_memo'),
                  entry: withMemo,
                  settings: settings,
                ),
                const SizedBox(height: 12),
                AnimatedMealEntryCard(
                  key: const Key('card_without_memo'),
                  entry: withoutMemo,
                  settings: settings,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // 1. 왼쪽에 정사각형 원형 링이 있고 내부에 칼로리(500 / kcal)가 표시되며, 오른쪽에 이름·메모가 배치됨
    final ringFinder = find.byKey(const Key('meal_macro_ring_with_memo'));
    final ringRect = tester.getRect(ringFinder);
    final nameRect = tester.getRect(find.text('아침 식사'));
    final memoRect =
        tester.getRect(find.byKey(const Key('meal_card_memo_with_memo')));

    expect(ringRect.width, closeTo(ringRect.height, 0.1));
    expect(ringRect.right, lessThanOrEqualTo(nameRect.left));
    expect(memoRect.top, greaterThan(nameRect.bottom));
    expect(
      find.descendant(of: ringFinder, matching: find.text('500')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: ringFinder, matching: find.text('kcal')),
      findsOneWidget,
    );

    // 2. 메모가 없는 카드도 동일한 링 크기를 유지하고 메모 텍스트가 없음
    final withoutMemoRingRect =
        tester.getRect(find.byKey(const Key('meal_macro_ring_without_memo')));
    expect(ringRect.size, withoutMemoRingRect.size);
    expect(
      find.byKey(const Key('meal_card_memo_without_memo')),
      findsNothing,
    );

    // 3. 링 위젯에 상대 점유율(1:2:3)이 정확히 전달됨
    final ringWidget = tester.widget<MealMacroRing>(ringFinder);
    expect(ringWidget.carbsRatio, closeTo(1 / 6, 0.001));
    expect(ringWidget.proteinRatio, closeTo(2 / 6, 0.001));
    expect(ringWidget.fatRatio, closeTo(3 / 6, 0.001));
  });

  testWidgets('식단 목록 카드는 바깥 끝부분 radius가 크고(20) 맞닿는 안쪽 경계는 작다(8)',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    BorderRadius cardRadiusAt(int index) {
      final card = find.byType(AnimatedMealEntryCard).at(index);
      final container = tester.widget<Container>(
        find.descendant(of: card, matching: find.byType(Container)).first,
      );
      return (container.decoration! as BoxDecoration).borderRadius!
          as BorderRadius;
    }

    // 1개만 있을 때는 상단·하단 모두 bentoOuterRadius(20)
    await _addMealViaDirectEntry(
      tester,
      name: '첫 번째 식사',
      carbs: '20',
      protein: '10',
      fat: '5',
    );
    final singleRadius = cardRadiusAt(0);
    expect(singleRadius.topLeft.x, AppSpacing.bentoOuterRadius);
    expect(singleRadius.bottomLeft.x, AppSpacing.bentoOuterRadius);

    // 3개일 때는 [상20/하8], [상8/하8], [상8/하20]
    await _addMealViaDirectEntry(
      tester,
      name: '두 번째 식사',
      carbs: '20',
      protein: '10',
      fat: '5',
    );
    await _addMealViaDirectEntry(
      tester,
      name: '세 번째 식사',
      carbs: '20',
      protein: '10',
      fat: '5',
    );

    final firstRadius = cardRadiusAt(0);
    final middleRadius = cardRadiusAt(1);
    final lastRadius = cardRadiusAt(2);

    expect(firstRadius.topLeft.x, AppSpacing.bentoOuterRadius);
    expect(firstRadius.bottomLeft.x, AppSpacing.bentoInnerRadius);
    expect(middleRadius.topLeft.x, AppSpacing.bentoInnerRadius);
    expect(middleRadius.bottomLeft.x, AppSpacing.bentoInnerRadius);
    expect(lastRadius.topLeft.x, AppSpacing.bentoInnerRadius);
    expect(lastRadius.bottomLeft.x, AppSpacing.bentoOuterRadius);
  });

  test('DietLogController.refreshDateIfNeeded는 과거 날짜를 보고 있을 때 오늘로 강제 이동시키지 않는다',
      () async {
    final settings = DietSettings();
    final today = settings.resolveLogicalDate(DateTime.now());
    final controller = DietLogController(
      initialDate: today,
      initialSettings: settings,
    );

    await controller.loadDate('2026-01-01', settings);
    expect(controller.selectedDate, '2026-01-01');

    await controller.refreshDateIfNeeded(settings);
    expect(controller.selectedDate, '2026-01-01');
  });

  testWidgets('스크롤된 상태에서 식단을 삭제해 스크롤 불가 상태가 되면 상단 그래프 위젯이 원상복구된다',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsController = DietSettingsController();
    final settings = settingsController.settings;
    final today = settings.resolveLogicalDate(DateTime.now());
    final logController = DietLogController(
      initialDate: today,
      initialSettings: settings,
    );
    addTearDown(settingsController.dispose);
    addTearDown(logController.dispose);

    await logController.addMeals(
      items: [
        for (var i = 1; i <= 10; i++)
          (
            name: '식사 $i',
            nutrition: const MealNutrition(
              calories: 200,
              carbs: 25,
              protein: 15,
              fat: 5,
            ),
            memo: null,
          ),
      ],
      currentSettings: settings,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DietTab(
            settingsController: settingsController,
            logController: logController,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 스크롤을 내려 상단 그래프 위젯을 축소시킴
    await tester.drag(
      find.byKey(const Key('diet_scroll_view')),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();

    final collapsedHeader = tester.widget<DietProgressHeader>(
      find.byType(DietProgressHeader),
    );
    expect(collapsedHeader.scrollOffset, greaterThan(0.0));

    // 항목 대부분을 삭제해 스크롤 불가능한 짧은 목록으로 변경
    final idsToDelete =
        logController.entries.take(8).map((e) => e.id).toList();
    for (final id in idsToDelete) {
      await logController.deleteMeal(id);
    }
    await tester.pumpAndSettle();

    // 상단 그래프 위젯이 애매하게 축소된 채 멈추지 않고 0으로 원상복구되어야 함
    final restoredHeader = tester.widget<DietProgressHeader>(
      find.byType(DietProgressHeader),
    );
    expect(restoredHeader.scrollOffset, 0.0);

    // 짧은 목록(2개)에서 세로 방향 드래그 시 탄성 스크롤이 우선 적용되어 카드가 실수로 삭제되지 않음
    final countBeforeDrag = logController.entries.length;
    await tester.drag(
      find.byType(AnimatedMealEntryCard).first,
      const Offset(-24, -180),
    );
    await tester.pumpAndSettle();
    expect(logController.entries.length, countBeforeDrag);
  });
}
