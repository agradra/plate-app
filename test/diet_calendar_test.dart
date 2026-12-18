import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/app.dart';
import 'package:plate_app/components/common/icons/calendar_icon.dart';
import 'package:plate_app/components/common/plate_side_popup.dart';
import 'package:plate_app/components/diet/diet_calendar_sidebar.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/models/meal_nutrition.dart';
import 'package:plate_app/state/diet_log_controller.dart';
import 'package:plate_app/state/diet_settings_controller.dart';
import 'package:plate_app/tabs/diet_tab.dart';
import 'package:plate_app/theme/app_colors.dart';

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
    expect(find.byKey(const Key('calendar_target_line')), findsOneWidget);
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

    // 오늘: 2000 kcal (허용 오차 ±5% 이내 -> accent)
    await logController.addMeal(
      name: '오늘 식단',
      nutrition: const MealNutrition(calories: 2000),
      currentSettings: settings,
    );
    // 어제: 2150 kcal (7.5% 오차 -> warning)
    await logController.loadDate(day1Str, settings);
    await logController.addMeal(
      name: '어제 식단',
      nutrition: const MealNutrition(calories: 2150),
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

    Color extractBarColor(String dateKey) {
      final container = tester.widget<AnimatedContainer>(
        find.byKey(Key('calendar_bar_fill_$dateKey')),
      );
      return (container.decoration! as BoxDecoration).color!;
    }

    // RGB 채널 비교 (선택 여부에 따른 alpha 차이 무시)
    expect(
      extractBarColor(todayStr).toARGB32() & 0x00FFFFFF,
      AppColors.accent.toARGB32() & 0x00FFFFFF,
    );
    expect(
      extractBarColor(day1Str).toARGB32() & 0x00FFFFFF,
      AppColors.warning.toARGB32() & 0x00FFFFFF,
    );
    expect(
      extractBarColor(day2Str).toARGB32() & 0x00FFFFFF,
      AppColors.danger.toARGB32() & 0x00FFFFFF,
    );
    // 기록이 없는 3일 전은 렌더링되지 않는다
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

    // 기록이 없는 2일 전은 목록에 없다
    expect(find.byKey(Key('calendar_day_$twoDaysAgoStr')), findsNothing);
    expect(find.byKey(Key('calendar_day_$yesterdayStr')), findsOneWidget);
    expect(find.byKey(Key('calendar_day_$threeDaysAgoStr')), findsOneWidget);

    // 아래 방향 드래그(reverse ListView에서 과거 방향 스크롤)로 어제 날짜 선택
    await tester.drag(
      find.byKey(const Key('calendar_bar_list')),
      const Offset(0, DietCalendarSidebar.rowHeight),
    );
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

    // 위 방향 드래그(reverse ListView에서 최신 날짜 방향 스크롤)로 오늘로 복귀
    await tester.drag(
      find.byKey(const Key('calendar_bar_list')),
      const Offset(0, -DietCalendarSidebar.rowHeight * 2),
    );
    await tester.pumpAndSettle();
    expect(logController.selectedDate, todayStr);
    expect(find.text('오늘 닭가슴살'), findsOneWidget);
  });
}
