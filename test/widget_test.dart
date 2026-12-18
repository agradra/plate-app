import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plate_app/app.dart';
import 'package:plate_app/components/common/expanding_segmented_bar.dart';
import 'package:plate_app/components/common/plate_title_logo.dart';
import 'package:plate_app/components/common/icons/bolt_icon.dart';
import 'package:plate_app/components/common/icons/dumbbell_icon.dart';
import 'package:plate_app/components/common/icons/utensils_icon.dart';
import 'package:plate_app/components/settings/macro_ratio_bar.dart';
import 'package:plate_app/models/app_tab.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/tabs/settings_tab.dart';

void main() {
  testWidgets('하단 바 버튼 클릭으로 식단, 운동, 설정 탭이 슬라이드 전환된다', (tester) async {
    await tester.pumpWidget(const PlateApp());

    // 기본 시작 탭: 식단
    expect(find.byKey(const Key('diet_progress_header')), findsOneWidget);
    final navWorkoutIcon = find.descendant(
      of: find.byKey(const Key('nav_tab_workout')),
      matching: find.byType(DumbbellIcon),
    );
    expect(tester.widget<UtensilsIcon>(find.byType(UtensilsIcon)).isActive, isTrue);
    expect(
      tester.widget<DumbbellIcon>(navWorkoutIcon).isActive,
      isFalse,
    );
    expect(tester.widget<BoltIcon>(find.byType(BoltIcon)).isActive, isFalse);

    // 운동 버튼 클릭 -> Coming Soon 표시
    await tester.tap(find.byKey(const Key('nav_tab_workout')));
    await tester.pumpAndSettle();
    expect(find.text('Coming Soon'), findsOneWidget);
    expect(
      tester.widget<DumbbellIcon>(navWorkoutIcon).isActive,
      isTrue,
    );
    expect(
      tester.widget<UtensilsIcon>(find.byType(UtensilsIcon)).isActive,
      isFalse,
    );

    // 설정 버튼 클릭 -> 설정 탭 표시
    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();
    expect(find.text('목표 칼로리'), findsOneWidget);
    expect(tester.widget<BoltIcon>(find.byType(BoltIcon)).isActive, isTrue);

    // 다시 식단 버튼 클릭 -> 식단 탭 표시
    await tester.tap(find.byKey(const Key('nav_tab_diet')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('diet_progress_header')), findsOneWidget);
  });

  testWidgets('ExpandingSegmentedBar가 상단 헤더에 배치되고 선택된 버튼만 가로로 펼쳐진다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final barFinder = find.byType(ExpandingSegmentedBar<AppTab>);
    expect(barFinder, findsOneWidget);
    expect(find.byKey(const Key('nav_tab_settings')), findsOneWidget);
    expect(find.byKey(const Key('nav_tab_workout')), findsOneWidget);
    expect(find.byKey(const Key('nav_tab_diet')), findsOneWidget);

    // 상단 헤더 우측 배치 확인
    final barRect = tester.getRect(barFinder);
    expect(barRect.top, lessThan(780 / 2));
    expect(barRect.right, greaterThan(300));

    // 상단 헤더 좌측 타이틀 로고 배치 확인
    final logoFinder = find.byKey(const Key('app_header_logo'));
    expect(logoFinder, findsOneWidget);
    expect(find.byType(PlateTitleLogo), findsOneWidget);
    final logoRect = tester.getRect(logoFinder);
    expect(logoRect.left, closeTo(16.0, 1.0));
    expect(logoRect.right, lessThan(barRect.left));
    expect(logoRect.center.dy, closeTo(barRect.center.dy, 2.0));

    final initialSettingsWidth =
        tester.getSize(find.byKey(const Key('nav_tab_settings'))).width;
    final initialDietWidth =
        tester.getSize(find.byKey(const Key('nav_tab_diet'))).width;

    // 시작 시 식단이 활성화되어 있으므로 설정보다 가로 크기가 크다
    expect(initialDietWidth, greaterThan(initialSettingsWidth));

    // 설정 클릭 시 설정 버튼이 커지고 식단 버튼은 줄어든다
    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();

    final expandedSettingsWidth =
        tester.getSize(find.byKey(const Key('nav_tab_settings'))).width;
    final collapsedDietWidth =
        tester.getSize(find.byKey(const Key('nav_tab_diet'))).width;

    expect(expandedSettingsWidth, greaterThan(initialSettingsWidth));
    expect(collapsedDietWidth, lessThan(initialDietWidth));
  });

  testWidgets('끝 버튼의 outerRadius가 height/2로 제한되어 안쪽 모서리 radius(8.0)가 유지된다',
      (tester) async {
    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    Container findButtonContainer(Key key) {
      return tester.widget<Container>(
        find.descendant(
          of: find.byKey(key),
          matching: find.byType(Container),
        ),
      );
    }

    final settingsRadius =
        (findButtonContainer(const Key('nav_tab_settings')).decoration!
                as BoxDecoration)
            .borderRadius! as BorderRadius;
    final dietRadius =
        (findButtonContainer(const Key('nav_tab_diet')).decoration!
                as BoxDecoration)
            .borderRadius! as BorderRadius;

    expect(settingsRadius.topLeft.x, 21.0);
    expect(settingsRadius.topRight.x, 8.0);
    expect(dietRadius.topLeft.x, 8.0);
    expect(dietRadius.topRight.x, 21.0);
  });

  testWidgets('식단(2)에서 설정(0)으로 이동할 때 중간 운동(1) 탭이 선택 상태로 깜빡이지 않는다',
      (tester) async {
    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    bool isTabSelected(Key key) {
      final semantics = tester.widget<Semantics>(
        find.descendant(
          of: find.byKey(key),
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.selected != null,
          ),
        ),
      );
      return semantics.properties.selected!;
    }

    expect(isTabSelected(const Key('nav_tab_diet')), isTrue);
    expect(isTabSelected(const Key('nav_tab_workout')), isFalse);

    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(isTabSelected(const Key('nav_tab_workout')), isFalse);
    expect(isTabSelected(const Key('nav_tab_settings')), isTrue);

    await tester.pump(const Duration(milliseconds: 100));
    expect(isTabSelected(const Key('nav_tab_workout')), isFalse);
    expect(isTabSelected(const Key('nav_tab_settings')), isTrue);

    await tester.pumpAndSettle();
    expect(isTabSelected(const Key('nav_tab_workout')), isFalse);
    expect(isTabSelected(const Key('nav_tab_settings')), isTrue);
  });

  testWidgets('아이콘 위젯이 교체되어도 기존 컨트롤러 연결이 끊어지지 않는다', (tester) async {
    final controller = BoltIconController();

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: BoltIcon(
            key: const ValueKey('old_bolt'),
            controller: controller,
          ),
        ),
      ),
    );

    // 새 BoltIcon이 먼저 initState()로 attach되고 기존 BoltIcon이 나중에 dispose()되는 상황
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: BoltIcon(
            key: const ValueKey('new_bolt'),
            controller: controller,
          ),
        ),
      ),
    );

    controller.startAnimation();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pumpAndSettle();
  });

  testWidgets('탭 전환 스프링 애니메이션 중에도 ExpandingSegmentedBar 전체 가로 크기가 일정하게 유지된다',
      (tester) async {
    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final barFinder = find.byType(ExpandingSegmentedBar<AppTab>);
    final initialWidth = tester.getSize(barFinder).width;

    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    for (final ms in [40, 40, 40, 40]) {
      await tester.pump(Duration(milliseconds: ms));
      expect(
        tester.getSize(barFinder).width,
        closeTo(initialWidth, 0.01),
      );
    }

    await tester.pumpAndSettle();
    expect(tester.getSize(barFinder).width, closeTo(initialWidth, 0.01));
  });

  testWidgets('LiquidGooeyMenu가 식단 탭 하단 우측에 56px로 배치되고 +버튼 클릭 시 서브 버튼이 펼쳐진다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final triggerFinder = find.byKey(const Key('gooey_menu_trigger'));
    expect(triggerFinder, findsOneWidget);

    final triggerRect = tester.getRect(triggerFinder);

    // 식단 탭 하단 우측 배치 및 확대된 56x56 크기 확인
    expect(triggerRect.width, 56.0);
    expect(triggerRect.height, 56.0);
    expect(triggerRect.right, greaterThan(300));
    expect(triggerRect.bottom, greaterThan(780 / 2));

    // + 버튼 클릭 -> 서브 버튼 3개가 트리거 중심에서 바깥으로 펼쳐짐
    await tester.tap(triggerFinder);
    await tester.pumpAndSettle();

    final mealCenter =
        tester.getCenter(find.byKey(const Key('gooey_action_meal')));
    final aiCenter =
        tester.getCenter(find.byKey(const Key('gooey_action_ai')));
    final bookmarkCenter =
        tester.getCenter(find.byKey(const Key('gooey_action_bookmark')));

    expect((mealCenter - triggerRect.center).distance, greaterThan(55));
    expect((aiCenter - triggerRect.center).distance, greaterThan(55));
    expect((bookmarkCenter - triggerRect.center).distance, greaterThan(55));

    // 서브 버튼 클릭 시 메뉴가 닫히고 AI 분석 팝업이 열림
    await tester.tap(find.byKey(const Key('gooey_action_ai')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gooey_action_ai')).hitTestable(), findsNothing);
    expect(find.text('AI 식단 분석'), findsOneWidget);

    // 팝업 닫기
    await tester.tap(find.byKey(const Key('plate_popup_close')));
    await tester.pumpAndSettle();

    // 운동 탭으로 전환하면 식단 탭의 + 버튼은 화면에 표시되지 않음
    await tester.tap(find.byKey(const Key('nav_tab_workout')));
    await tester.pumpAndSettle();
    expect(find.text('Coming Soon'), findsOneWidget);
    expect(triggerFinder.hitTestable(), findsNothing);
  });

  testWidgets('헤더 좌측의 이전·화면 켜짐 유지 버튼은 제거되고 화면 켜짐 유지 스위치가 설정 탭에 배치된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('header_action_back')), findsNothing);
    expect(find.byKey(const Key('header_action_keep_awake')), findsNothing);

    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();

    final switchFinder = find.byKey(const Key('settings_keep_awake_switch'));
    await tester.scrollUntilVisible(
      switchFinder,
      200,
      scrollable: find
          .descendant(
            of: find.byType(SettingsTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();

    expect(switchFinder, findsOneWidget);
    expect(tester.widget<Switch>(switchFinder).value, isFalse);

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(switchFinder).value, isTrue);

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(switchFinder).value, isFalse);
  });

  testWidgets('탭 간 좌우 손가락 스와이프로는 탭이 전환되지 않는다', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('diet_progress_header')), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();

    // 여전히 식단 탭에 머무름
    expect(find.byKey(const Key('diet_progress_header')), findsOneWidget);
    expect(find.text('Coming Soon'), findsNothing);
  });

  testWidgets('설정 탭에서 목표 칼로리, 탄단지 비율 확장, 오차율, 리셋 시간이 정상 동작한다',
      (tester) async {
    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 설정 탭으로 이동
    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();

    expect(find.text('목표 칼로리'), findsOneWidget);
    expect(find.text('탄·단·지 비율'), findsOneWidget);

    // +100 버튼 클릭 -> 2100 kcal 반영
    await tester.tap(find.byKey(const Key('calories_plus_100')));
    await tester.pumpAndSettle();
    expect(find.text('2100'), findsOneWidget);

    // 탄수화물 바 클릭 -> 당류 비율 섹션 확장 + 슬라이더 조작
    await tester.tap(find.byKey(const Key('macro_segment_carbs')));
    await tester.pumpAndSettle();
    expect(find.text('당류 비율 (탄수화물 대비)'), findsOneWidget);
    await tester.drag(
      find.descendant(
        of: find.byType(SettingsTab),
        matching: find.byType(Slider),
      ).first,
      const Offset(40, 0),
    );
    await tester.pumpAndSettle();

    // 지방 바 클릭 -> 포화지방 / 트랜스지방 비율 섹션 확장 + 슬라이더 조작 후 접기
    await tester.tap(find.byKey(const Key('macro_segment_fat')));
    await tester.pumpAndSettle();
    expect(find.text('포화지방 비율 (지방 대비)'), findsOneWidget);
    expect(find.text('트랜스지방 비율 (지방 대비)'), findsOneWidget);
    await tester.drag(
      find.descendant(
        of: find.byType(SettingsTab),
        matching: find.byType(Slider),
      ).first,
      const Offset(40, 0),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('macro_segment_protein')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 리셋 시간 기본 AM 04:00 확인 및 +1시간 조작
    await tester.scrollUntilVisible(
      find.text('AM 04:00'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(SettingsTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('AM 04:00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('reset_hour_plus')));
    await tester.pumpAndSettle();
    expect(find.text('AM 05:00'), findsOneWidget);
  });

  testWidgets('MacroRatioBar는 100/0/0 상태에서도 핸들이 잠기지 않고 왼쪽 드래그로 빠져나올 수 있다',
      (tester) async {
    var settings = DietSettings(
      carbsPercent: 100,
      proteinPercent: 0,
      fatPercent: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return MacroRatioBar(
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
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const Key('macro_handle_carbs_protein')),
      const Offset(-120, 0),
    );
    await tester.pumpAndSettle();

    expect(settings.carbsPercent, lessThan(100));
    expect(settings.carbsPercent + settings.proteinPercent + settings.fatPercent, 100);
  });

  testWidgets('입력창 포커스 상태에서 바깥 영역이나 다른 버튼을 탭하면 포커스가 해제된다', (tester) async {
    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 설정 탭으로 이동해 목표 칼로리 입력창에 포커스
    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();

    final caloriesInput = find.byKey(const Key('target_calories_input'));
    await tester.tap(caloriesInput);
    await tester.pumpAndSettle();

    final inputWidget = tester.widget<TextField>(caloriesInput);
    expect(inputWidget.focusNode?.hasFocus, isTrue);

    // 입력창 바깥 영역(카드 제목) 탭 -> 포커스 해제
    await tester.tap(find.text('목표 칼로리'));
    await tester.pumpAndSettle();
    expect(inputWidget.focusNode?.hasFocus, isFalse);

    // 다시 포커스 후 다른 버튼(식단 탭) 탭 -> 포커스 해제 및 탭 전환 정상 동작
    await tester.tap(caloriesInput);
    await tester.pumpAndSettle();
    expect(inputWidget.focusNode?.hasFocus, isTrue);

    await tester.tap(find.byKey(const Key('nav_tab_diet')));
    await tester.pumpAndSettle();
    expect(inputWidget.focusNode?.hasFocus, isFalse);
    expect(find.byKey(const Key('diet_progress_header')), findsOneWidget);
  });
}
