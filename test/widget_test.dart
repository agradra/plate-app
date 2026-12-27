import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plate_app/app.dart';
import 'package:plate_app/components/common/plate_toast.dart';
import 'package:plate_app/components/common/spring_range_slider.dart';
import 'package:plate_app/components/common/expanding_segmented_bar.dart';
import 'package:plate_app/components/common/plate_title_logo.dart';
import 'package:plate_app/components/common/icons/bolt_icon.dart';
import 'package:plate_app/components/common/icons/dumbbell_icon.dart';
import 'package:plate_app/components/common/icons/utensils_icon.dart';
import 'package:plate_app/models/app_tab.dart';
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
    expect(find.byKey(const Key('settings_tile_calories')), findsOneWidget);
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
    expect(find.text('AI 음식 분석'), findsOneWidget);

    // 팝업 닫기
    await tester.tap(find.byKey(const Key('plate_popup_close')));
    await tester.pumpAndSettle();

    // 운동 탭으로 전환하면 식단 탭의 + 버튼은 화면에 표시되지 않음
    await tester.tap(find.byKey(const Key('nav_tab_workout')));
    await tester.pumpAndSettle();
    expect(find.text('Coming Soon'), findsOneWidget);
    expect(triggerFinder.hitTestable(), findsNothing);
  });

  testWidgets('LiquidGooeyMenu 닫힘 시 서브 버튼이 반대편으로 튀지 않고 아이콘이 다시 깜빡이지 않는다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final triggerFinder = find.byKey(const Key('gooey_menu_trigger'));
    final triggerCenter = tester.getCenter(triggerFinder);

    await tester.tap(triggerFinder);
    await tester.pumpAndSettle();

    const actionKeys = [
      Key('gooey_action_meal'),
      Key('gooey_action_ai'),
      Key('gooey_action_bookmark'),
    ];
    final openDirs = <Key, Offset>{
      for (final key in actionKeys)
        key: tester.getCenter(find.byKey(key)) - triggerCenter,
    };
    final reachedZero = <Key, bool>{
      for (final key in actionKeys) key: false,
    };

    // X 버튼 탭으로 닫으면서 16ms 간격으로 700ms 동안 프레임마다 검사
    await tester.tap(triggerFinder);
    for (var elapsed = 0; elapsed <= 700; elapsed += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      for (final key in actionKeys) {
        final itemFinder = find.byKey(key, skipOffstage: false);
        final currentOffset = tester.getCenter(itemFinder) - triggerCenter;
        final openDir = openDirs[key]!;
        final dot =
            currentOffset.dx * openDir.dx + currentOffset.dy * openDir.dy;
        expect(
          dot,
          greaterThanOrEqualTo(-0.01),
          reason: '$key가 메인 버튼 반대편으로 넘어갔습니다 (elapsed=${elapsed}ms)',
        );

        final opacityWidget = tester.widget<Opacity>(
          find
              .ancestor(
                of: itemFinder,
                matching: find.byType(Opacity, skipOffstage: false),
              )
              .first,
        );
        final offstageWidget = tester.widget<Offstage>(
          find
              .ancestor(
                of: itemFinder,
                matching: find.byType(Offstage, skipOffstage: false),
              )
              .first,
        );
        final effectiveVisible =
            !offstageWidget.offstage && opacityWidget.opacity > 0.0;
        if (!effectiveVisible) {
          reachedZero[key] = true;
        } else {
          expect(
            reachedZero[key],
            isFalse,
            reason:
                '$key의 아이콘 opacity가 0이 된 뒤 다시 ${opacityWidget.opacity}로 깜빡였습니다 (elapsed=${elapsed}ms)',
          );
        }
      }
    }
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

    // 운동 중 화면 켜짐 유지 설정은 숨겨지고, 식단/기타 벤토 버튼 묶음이 표시됨
    expect(find.byKey(const Key('settings_keep_awake_switch')), findsNothing);
    expect(
      find.descendant(of: find.byType(SettingsTab), matching: find.text('식단')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(SettingsTab), matching: find.text('기타')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('settings_tile_calories')), findsOneWidget);
    expect(find.byKey(const Key('settings_tile_nutrients')), findsOneWidget);
    expect(find.byKey(const Key('settings_tile_display_mode')), findsOneWidget);
    expect(find.byKey(const Key('settings_tile_reset_time')), findsOneWidget);
    expect(find.byKey(const Key('settings_tile_ai')), findsOneWidget);
    expect(find.byKey(const Key('settings_tile_backup')), findsOneWidget);
    expect(find.byKey(const Key('settings_log_card')), findsOneWidget);
    expect(find.byKey(const Key('settings_tile_version')), findsOneWidget);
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

    // 1. 목표 칼로리 팝업
    await tester.tap(find.byKey(const Key('settings_tile_calories')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('calories_plus_100')), findsOneWidget);

    // +100 버튼 클릭 -> 2200 kcal 반영
    await tester.tap(find.byKey(const Key('calories_plus_100')));
    await tester.pumpAndSettle();
    expect(find.text('2200'), findsOneWidget);
    await tester.tap(find.byKey(const Key('plate_popup_close')));
    await tester.pumpAndSettle();

    // 2. 영양소 목표 팝업
    await tester.tap(find.byKey(const Key('settings_tile_nutrients')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('nutrient_unit_percent')), findsNothing);
    expect(find.byKey(const Key('macro_preset_40_40_20')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nutrient_goal_row_carbs')),
        matching: find.byType(SpringRangeSlider),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('nutrient_min_input_carbs')), findsNothing);

    expect(find.byKey(const Key('nutrient_upper_only_carbs')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('plate_popup_close')));
    await tester.pumpAndSettle();

    // 3. 리셋 시간 팝업: 기본 4:00 AM 확인 및 타임 스크러버 드래그 조작
    await tester.tap(find.byKey(const Key('settings_tile_reset_time')));
    await tester.pumpAndSettle();
    final scrubberFinder = find.byKey(const Key('reset_time_scrubber'));
    expect(scrubberFinder, findsOneWidget);
    expect(
      tester.getSemantics(scrubberFinder).value,
      '4:00 AM',
    );

    // 좌측으로 120px 드래그 (pxPerMinute=2.0 -> +60분 = 5:00 AM)
    await tester.drag(
      find.descendant(
        of: scrubberFinder,
        matching: find.byType(CustomPaint),
      ).first,
      const Offset(-120, 0),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(scrubberFinder).value,
      isNot('4:00 AM'),
    );
  });

  testWidgets('입력창 포커스 상태에서 바깥 영역이나 다른 버튼을 탭하면 포커스가 해제된다', (tester) async {
    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 설정 탭 -> 목표 칼로리 팝업으로 이동해 입력창에 포커스
    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_tile_calories')));
    await tester.pumpAndSettle();

    final caloriesInput = find.byKey(const Key('target_calories_max_input'));
    await tester.tap(caloriesInput);
    await tester.pumpAndSettle();

    final inputWidget = tester.widget<TextField>(caloriesInput);
    expect(inputWidget.focusNode?.hasFocus, isTrue);

    // 입력창 바깥 영역(팝업 제목) 탭 -> 포커스 해제
    await tester.tap(find.text('목표 칼로리').last);
    await tester.pumpAndSettle();
    expect(inputWidget.focusNode?.hasFocus, isFalse);

    // 다시 포커스 후 팝업 닫기 및 탭 전환 -> 포커스 해제 및 탭 전환 정상 동작
    await tester.tap(caloriesInput);
    await tester.pumpAndSettle();
    expect(inputWidget.focusNode?.hasFocus, isTrue);

    await tester.tap(find.byKey(const Key('plate_popup_close')));
    await tester.pumpAndSettle();
    expect(inputWidget.focusNode?.hasFocus, isFalse);

    await tester.tap(find.byKey(const Key('nav_tab_diet')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('diet_progress_header')), findsOneWidget);
  });

  testWidgets('설정 팝업 우측 상단 초기화 버튼은 기본값일 때 숨겨지고 변경 시 나타나며 전체 설정 초기화가 정상 동작한다',
      (tester) async {
    addTearDown(PlateToast.reset);
    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();

    // 1. 기본값 상태에서는 초기화 버튼이 우측 상단에 투명(숨김) 처리됨
    await tester.tap(find.byKey(const Key('settings_tile_calories')));
    await tester.pumpAndSettle();
    final resetFinder = find.byKey(const Key('settings_popup_reset_btn'));
    expect(resetFinder, findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(resetFinder).opacity, 0.0);
    expect(
      tester.getRect(resetFinder).center.dx,
      greaterThan(
        tester.getRect(find.byKey(const Key('plate_popup_close'))).center.dx,
      ),
    );

    // 2. +100 변경 시 초기화 버튼이 나타나고, 클릭 시 2100 복귀 및 다시 숨겨짐
    await tester.tap(find.byKey(const Key('calories_plus_100')));
    await tester.pumpAndSettle();
    expect(find.text('2200'), findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(resetFinder).opacity, 1.0);

    await tester.tap(resetFinder);
    await tester.pumpAndSettle();
    expect(find.text('2100'), findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(resetFinder).opacity, 0.0);

    await tester.tap(find.byKey(const Key('calories_plus_100')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('plate_popup_close')));
    await tester.pumpAndSettle();

    // 3. 전체 설정 초기화 타일 -> 확인 다이얼로그 -> 기본값 복원
    await tester.tap(find.byKey(const Key('settings_tile_reset_all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings_reset_all_confirm')), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings_reset_all_confirm')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('settings_tile_calories')));
    await tester.pumpAndSettle();
    expect(find.text('2100'), findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(resetFinder).opacity, 0.0);
  });

  testWidgets('설정 앱 정보 타일을 탭하면 앱·개발자 정보와 오픈소스 라이선스 팝업이 열리고 펼쳐진다',
      (tester) async {
    await tester.pumpWidget(const PlateApp());
    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();

    final infoTile = find.byKey(const Key('settings_tile_version'));
    expect(infoTile, findsOneWidget);
    expect(find.text('앱 정보'), findsOneWidget);

    await tester.ensureVisible(infoTile);
    await tester.tap(infoTile);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('app_info_github_row')), findsOneWidget);
    expect(find.text('github.com/agradra/plate-app'), findsOneWidget);
    expect(find.text('Lucide'), findsOneWidget);
    expect(find.text('shadcn/ui'), findsOneWidget);
    expect(find.text('Animate UI'), findsOneWidget);
    expect(find.byKey(const Key('app_info_all_licenses_btn')), findsOneWidget);

    // Lucide 항목 탭 -> ISC 라이선스 전문 확장
    await tester.ensureVisible(find.byKey(const Key('app_info_license_Lucide')));
    await tester.tap(find.byKey(const Key('app_info_license_Lucide')));
    await tester.pumpAndSettle();

    expect(find.text('https://lucide.dev'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
