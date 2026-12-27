import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/app.dart';
import 'package:plate_app/components/common/icons/calendar_icon.dart';
import 'package:plate_app/components/common/plate_side_popup.dart';
import 'package:plate_app/components/diet/diet_progress_header.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/models/meal_nutrition.dart';
import 'package:plate_app/state/diet_log_controller.dart';
import 'package:plate_app/state/diet_settings_controller.dart';
import 'package:plate_app/tabs/diet_tab.dart';

DateTime _parseDate(String ymd) {
  final p = ymd.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

String _formatDateKey(DateTime d) {
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

void main() {
  testWidgets('달력 사이드바에서 상단 요약 블럭과 기록이 없는 과거 날짜는 렌더링되지 않는다', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final calendarBtn = find.byKey(const Key('diet_calendar_btn'));
    expect(calendarBtn, findsOneWidget);
    expect(find.byType(CalendarIcon), findsOneWidget);

    // 좌측 하단 위치 검증
    final rect = tester.getRect(calendarBtn);
    expect(rect.left, lessThan(80));
    expect(rect.bottom, greaterThan(700));

    // 오늘 날짜 라벨 검증
    final settings = DietSettings();
    final today = _parseDate(settings.resolveLogicalDate(DateTime.now()));
    final expectedLabel = '${today.month}월 ${today.day}일';
    expect(
      tester
          .widget<Text>(find.byKey(const Key('diet_calendar_date_label')))
          .data,
      expectedLabel,
    );

    // 버튼 클릭 -> 좌측 사이드 팝업 열림
    await tester.tap(calendarBtn);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('plate_side_popup_sheet')), findsOneWidget);
    expect(find.byKey(const Key('calendar_target_line')), findsNothing);
    expect(find.text('목표'), findsNothing);
    expect(find.byKey(const Key('calendar_bar_list')), findsOneWidget);

    // 상단 요약 블럭 및 범례가 제거되었는지 검증
    expect(find.byKey(const Key('calendar_jump_today_btn')), findsNothing);
    expect(find.text('적정'), findsNothing);
    expect(find.text('목표선'), findsNothing);

    // 사이드 팝업이 좌측에 붙어 열렸는지 검증
    final sheetRect =
        tester.getRect(find.byKey(const Key('plate_side_popup_sheet')));
    expect(sheetRect.left, closeTo(0, 1.0));
    expect(sheetRect.right, lessThan(390));

    // 오늘은 기본 앵커로 렌더링되고, 기록이 없는 어제는 렌더링되지 않음
    final todayKey = _formatDateKey(today);
    final yesterdayKey =
        _formatDateKey(DateTime(today.year, today.month, today.day - 1));
    expect(find.byKey(Key('calendar_day_$todayKey')), findsOneWidget);
    expect(find.byKey(Key('calendar_day_$yesterdayKey')), findsNothing);

    // 바깥 어두운 영역 클릭 -> 사이드 팝업 닫힘
    await tester.tapAt(const Offset(375, 420));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plate_side_popup_sheet')), findsNothing);
  });

  testWidgets('달력 막대 색상이 허용/경고 오차율에 따라 변경되고 미기록 날짜는 제외된다', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsController = DietSettingsController();
    final settings = settingsController.settings; // 2000 kcal, ±5%, ±10%
    final todayStr = settings.resolveLogicalDate(DateTime.now());
    final today = _parseDate(todayStr);
    final day1Str =
        _formatDateKey(DateTime(today.year, today.month, today.day - 1));
    final day2Str =
        _formatDateKey(DateTime(today.year, today.month, today.day - 2));
    final day3Str =
        _formatDateKey(DateTime(today.year, today.month, today.day - 3));

    final logController = DietLogController(
      initialDate: todayStr,
      initialSettings: settings,
    );
    addTearDown(() {
      logController.dispose();
      settingsController.dispose();
    });

    // 오늘: 2000 kcal (범위 1900~2100 내 -> paletteGreen)
    await logController.addMeal(
      name: '오늘 식단',
      nutrition: const MealNutrition(calories: 2000),
      currentSettings: settings,
    );
    // 어제: 1500 kcal (최소 미만 -> warning)
    await logController.loadDate(day1Str, settings);
    await logController.addMeal(
      name: '어제 식단',
      nutrition: const MealNutrition(calories: 1500),
      currentSettings: settings,
    );
    // 2일 전: 2500 kcal (25% 오차 -> fail/danger)
    await logController.loadDate(day2Str, settings);
    await logController.addMeal(
      name: '그제 식단',
      nutrition: const MealNutrition(calories: 2500),
      currentSettings: settings,
    );
    await logController.loadDate(todayStr, settings);

    final sideController = PlateSidePopupController();
    addTearDown(sideController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PlateSidePopupScope(
          notifier: sideController,
          child: PlateSidePopupHost(
            controller: sideController,
            child: Scaffold(
              body: DietTab(
                settingsController: settingsController,
                logController: logController,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('diet_calendar_btn')));
    await tester.pumpAndSettle();

    DietGoalStatus extractBarStatus(String dateKey) {
      final bar = tester.widget<InsetSegmentedBar>(
        find.byKey(Key('calendar_bar_fill_$dateKey')),
      );
      return bar.status;
    }

    expect(extractBarStatus(todayStr), DietGoalStatus.inRange);
    expect(extractBarStatus(day1Str), DietGoalStatus.under);
    expect(extractBarStatus(day2Str), DietGoalStatus.over);
    expect(
      tester.widget<Text>(find.byKey(Key('calendar_percent_$todayStr'))).data,
      '95%',
    );
    // 기록이 없는 3일 전(가장 오래된 기록보다 이전)은 렌더링되지 않는다
    expect(find.byKey(Key('calendar_day_$day3Str')), findsNothing);
  });

  testWidgets('기록된 날짜만 스크롤·탭으로 선택할 수 있고 하단 버튼과 식단 화면이 해당 날짜로 갱신된다',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsController = DietSettingsController();
    final settings = settingsController.settings;
    final todayStr = settings.resolveLogicalDate(DateTime.now());
    final today = _parseDate(todayStr);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final yesterdayStr = _formatDateKey(yesterday);
    final twoDaysAgoStr =
        _formatDateKey(DateTime(today.year, today.month, today.day - 2));
    final threeDaysAgo = DateTime(today.year, today.month, today.day - 3);
    final threeDaysAgoStr = _formatDateKey(threeDaysAgo);

    final logController = DietLogController(
      initialDate: todayStr,
      initialSettings: settings,
    );
    addTearDown(() {
      logController.dispose();
      settingsController.dispose();
    });

    await logController.addMeal(
      name: '오늘 닭가슴살',
      nutrition: const MealNutrition(calories: 450),
      currentSettings: settings,
    );
    await logController.loadDate(yesterdayStr, settings);
    await logController.addMeal(
      name: '어제 샐러드',
      nutrition: const MealNutrition(calories: 380),
      currentSettings: settings,
    );
    await logController.loadDate(threeDaysAgoStr, settings);
    await logController.addMeal(
      name: '3일전 연어',
      nutrition: const MealNutrition(calories: 620),
      currentSettings: settings,
    );
    await logController.loadDate(todayStr, settings);

    final sideController = PlateSidePopupController();
    addTearDown(sideController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PlateSidePopupScope(
          notifier: sideController,
          child: PlateSidePopupHost(
            controller: sideController,
            child: Scaffold(
              body: DietTab(
                settingsController: settingsController,
                logController: logController,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 오늘 식단이 보이는 상태
    expect(find.text('오늘 닭가슴살'), findsOneWidget);

    // 달력 열기
    await tester.tap(find.byKey(const Key('diet_calendar_btn')));
    await tester.pumpAndSettle();

    // 과거 기록(3일 전)이 존재하므로 기록이 없는 2일 전은 점선 바로 렌더링되며 탭으로 선택 가능함
    expect(find.byKey(Key('calendar_day_$twoDaysAgoStr')), findsOneWidget);
    expect(
      find.byKey(Key('calendar_empty_mark_$twoDaysAgoStr')),
      findsOneWidget,
    );
    expect(find.byKey(Key('calendar_bar_fill_$twoDaysAgoStr')), findsNothing);
    expect(find.byKey(Key('calendar_day_$yesterdayStr')), findsOneWidget);
    expect(find.byKey(Key('calendar_day_$threeDaysAgoStr')), findsOneWidget);

    await tester.tap(find.byKey(Key('calendar_day_$twoDaysAgoStr')));
    await tester.pumpAndSettle();
    expect(logController.selectedDate, twoDaysAgoStr);

    // 어제 날짜 탭으로 선택
    await tester.tap(find.byKey(Key('calendar_day_$yesterdayStr')));
    await tester.pumpAndSettle();

    expect(logController.selectedDate, yesterdayStr);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('diet_calendar_date_label')))
          .data,
      '${yesterday.month}월 ${yesterday.day}일',
    );
    expect(find.text('어제 샐러드'), findsOneWidget);
    expect(find.text('오늘 닭가슴살'), findsNothing);

    // 3일 전 직접 탭으로 이동
    await tester.tap(find.byKey(Key('calendar_day_$threeDaysAgoStr')));
    await tester.pumpAndSettle();
    expect(logController.selectedDate, threeDaysAgoStr);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('diet_calendar_date_label')))
          .data,
      '${threeDaysAgo.month}월 ${threeDaysAgo.day}일',
    );
    expect(find.text('3일전 연어'), findsOneWidget);

    // 오늘 직접 탭으로 복귀
    await tester.tap(find.byKey(Key('calendar_day_$todayStr')));
    await tester.pumpAndSettle();
    expect(logController.selectedDate, todayStr);
    expect(find.text('오늘 닭가슴살'), findsOneWidget);
  });

  testWidgets('달력 팝업을 열 때 오늘은 하단, 과거 날짜는 최대 세로 중앙에 배치된다', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsController = DietSettingsController();
    final settings = settingsController.settings;
    final todayStr = settings.resolveLogicalDate(DateTime.now());
    final today = _parseDate(todayStr);

    final logController = DietLogController(
      initialDate: todayStr,
      initialSettings: settings,
    );
    addTearDown(() {
      logController.dispose();
      settingsController.dispose();
    });

    final dateKeys = <String>[];
    for (var i = 0; i < 20; i++) {
      final dStr = _formatDateKey(
        DateTime(today.year, today.month, today.day - i),
      );
      dateKeys.add(dStr);
      await logController.loadDate(dStr, settings);
      await logController.addMeal(
        name: '$i일전 식단',
        nutrition: MealNutrition(calories: 1500 + i * 20),
        currentSettings: settings,
      );
    }

    Future<void> openCalendarFor(String selectedDate) async {
      await logController.loadDate(selectedDate, settings);
      final sideController = PlateSidePopupController();
      addTearDown(sideController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: PlateSidePopupScope(
            notifier: sideController,
            child: PlateSidePopupHost(
              controller: sideController,
              child: Scaffold(
                body: DietTab(
                  settingsController: settingsController,
                  logController: logController,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('diet_calendar_btn')));
      await tester.pumpAndSettle();
    }

    // 1. 오늘(index 0) 선택 시 목록 맨 아래에 위치
    await openCalendarFor(dateKeys[0]);
    var listRect = tester.getRect(find.byKey(const Key('calendar_bar_list')));
    final todayRect =
        tester.getRect(find.byKey(Key('calendar_day_${dateKeys[0]}')));
    expect(todayRect.bottom, closeTo(listRect.bottom, 2.0));

    // 2. 오늘과 가까운 날짜(index 2) 선택 시 오늘이 하단에 고정되고 선택 항목은 중앙보다 아래에 위치
    await openCalendarFor(dateKeys[2]);
    listRect = tester.getRect(find.byKey(const Key('calendar_bar_list')));
    final nearTodayRect =
        tester.getRect(find.byKey(Key('calendar_day_${dateKeys[0]}')));
    final day2Rect =
        tester.getRect(find.byKey(Key('calendar_day_${dateKeys[2]}')));
    expect(nearTodayRect.bottom, closeTo(listRect.bottom, 2.0));
    expect(day2Rect.center.dy, greaterThan(listRect.center.dy));

    // 3. 오래된 날짜(index 12) 선택 시 세로 중앙에 배치
    await openCalendarFor(dateKeys[12]);
    listRect = tester.getRect(find.byKey(const Key('calendar_bar_list')));
    final day12Rect =
        tester.getRect(find.byKey(Key('calendar_day_${dateKeys[12]}')));
    expect(day12Rect.center.dy, closeTo(listRect.center.dy, 2.0));

    // 4. 가장 오래된 날짜(index 19) 선택 시에도 중앙을 넘기지 않고 중앙에 배치
    await openCalendarFor(dateKeys[19]);
    listRect = tester.getRect(find.byKey(const Key('calendar_bar_list')));
    final day19Rect =
        tester.getRect(find.byKey(Key('calendar_day_${dateKeys[19]}')));
    expect(day19Rect.center.dy, closeTo(listRect.center.dy, 2.0));
  });

  testWidgets('달력 사이드바가 닫힌 직후 약간의 지연을 두고 CalendarIcon 애니메이션이 재생된다',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final calendarBtn = find.byKey(const Key('diet_calendar_btn'));
    expect(find.byType(CalendarIcon), findsOneWidget);

    // 1. 팝업 열기: 아직 아이콘 애니메이션이 시작되지 않은 상태
    await tester.tap(calendarBtn);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plate_side_popup_sheet')), findsOneWidget);

    // 2. 바깥 영역 탭 -> 닫힘 애니메이션 완료(280ms) 직후에는 80ms 지연 전이므로 아이콘이 정지 상태
    await tester.tapAt(const Offset(375, 420));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.byKey(const Key('plate_side_popup_sheet')), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);

    // 3. 80ms 지연 후 애니메이션이 시작되고, 약 900ms 후 정상 종료된다
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);

    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('달력 사이드바 본문을 좌측으로 스와이프하면 닫히고 우측으로 스와이프해도 확장되지 않는다',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('diet_calendar_btn')));
    await tester.pumpAndSettle();

    final sheetFinder = find.byKey(const Key('plate_side_popup_sheet'));
    final listFinder = find.byKey(const Key('calendar_bar_list'));
    final initialRect = tester.getRect(sheetFinder);

    // 우측 스와이프: 반대편으로 확장되거나 닫히지 않음
    await tester.drag(listFinder, const Offset(180, 0));
    await tester.pumpAndSettle();
    expect(sheetFinder, findsOneWidget);
    expect(tester.getRect(sheetFinder), initialRect);

    // 좌측 스와이프: 본문을 밀어 즉시 닫힘
    await tester.drag(listFinder, const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(sheetFinder, findsNothing);
  });

  testWidgets('좌측 사이드 팝업은 상단 상태바(padding.top) 영역을 침범하지 않는다',
      (tester) async {
    final controller = PlateSidePopupController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(400, 800),
          padding: EdgeInsets.only(top: 44),
        ),
        child: MaterialApp(
          home: PlateSidePopupHost(
            controller: controller,
            child: const Scaffold(body: SizedBox.expand()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    controller.open(
      PlateSidePopupRequest(
        title: '식단 달력',
        builder: (_, _) => const SizedBox.expand(),
      ),
    );
    await tester.pumpAndSettle();

    final rect = tester.getRect(find.byKey(const Key('plate_side_popup_sheet')));
    expect(rect.top, 44.0);
    expect(rect.bottom, 600.0);
  });

  test('과거 날짜에서 addMealToToday를 호출하면 오늘 날짜에만 추가된다', () async {
    final settings = DietSettings();
    final todayStr = settings.resolveLogicalDate(DateTime.now());
    final today = _parseDate(todayStr);
    final yesterdayStr =
        _formatDateKey(DateTime(today.year, today.month, today.day - 1));

    final logController = DietLogController(
      initialDate: yesterdayStr,
      initialSettings: settings,
    );
    addTearDown(logController.dispose);

    await logController.addMeal(
      name: '어제 저녁',
      nutrition: const MealNutrition(calories: 600),
      currentSettings: settings,
    );

    final added = await logController.addMealToToday(
      name: '어제 저녁',
      nutrition: const MealNutrition(calories: 600),
      currentSettings: settings,
    );

    expect(added.date, todayStr);
    expect(logController.selectedDate, yesterdayStr);
    expect(logController.entries.length, 1);
    expect(logController.dailySummaries[todayStr]?.mealCount, 1);
    expect(logController.dailySummaries[todayStr]?.totalCalories, 600);

    await logController.loadDate(todayStr, settings);
    expect(logController.entries.length, 1);
    expect(logController.entries.first.name, '어제 저녁');
    expect(logController.entries.first.date, todayStr);
  });
}
