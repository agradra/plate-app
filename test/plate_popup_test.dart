import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/app.dart';
import 'package:plate_app/components/common/plate_popup.dart';
import 'package:plate_app/components/common/plate_side_popup.dart';
import 'package:plate_app/components/diet/meal_action_popup.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/models/meal_entry.dart';
import 'package:plate_app/state/popup_controller.dart';
import 'package:plate_app/tabs/diet_tab.dart';
import 'package:plate_app/theme/app_spacing.dart';

void main() {
  testWidgets('부분 높이 팝업은 상단 라운딩이 적용되고, 어두운 바깥 영역 터치로 닫히며, 열려있는 동안 탭 전환과 스와이프가 차단된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final dietContext = tester.element(find.byType(DietTab));
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 0.5,
        title: '반쪽 팝업',
        builder: (_, _) => const Center(child: Text('팝업 본문')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('팝업 본문'), findsOneWidget);

    final sheet = tester.widget<Material>(
      find.byKey(const Key('plate_popup_sheet')),
    );
    expect(
      sheet.borderRadius,
      const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusLg)),
    );

    // 팝업이 열려 있는 동안 좌우 스와이프로 탭 전환 불가 (팝업도 유지됨)
    await tester.drag(
      find.byType(PageView),
      const Offset(300, 0),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.text('Coming Soon'), findsNothing);
    expect(find.byKey(const Key('diet_progress_header')), findsOneWidget);
    expect(find.text('팝업 본문'), findsOneWidget);

    // 팝업이 열려 있는 동안 바깥(헤더) 영역 터치 시 탭은 바뀌지 않고 팝업만 닫힘
    await tester.tap(
      find.byKey(const Key('nav_tab_workout')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.text('Coming Soon'), findsNothing);
    expect(find.byKey(const Key('diet_progress_header')), findsOneWidget);
    expect(find.text('팝업 본문'), findsNothing);
  });

  testWidgets('전체 화면 팝업은 상단 라운딩이 유지되고 상태바 아래까지만 채워지며 좌측 상단 X 버튼으로 닫힌다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 40);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final dietContext = tester.element(find.byType(DietTab));
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 1.0,
        title: '전체 팝업',
        builder: (_, _) => const Center(child: Text('전체 화면 본문')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('전체 화면 본문'), findsOneWidget);

    final sheet = tester.widget<Material>(
      find.byKey(const Key('plate_popup_sheet')),
    );
    expect(
      sheet.borderRadius,
      const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusLg)),
    );
    final sheetRect = tester.getRect(find.byKey(const Key('plate_popup_sheet')));
    expect(sheetRect.top, closeTo(40, 1.0));

    final closeFinder = find.byKey(const Key('plate_popup_close'));
    expect(closeFinder, findsOneWidget);
    final closeRect = tester.getRect(closeFinder);
    expect(closeRect.left, lessThan(80));
    expect(closeRect.top, lessThan(120));

    await tester.tap(closeFinder);
    await tester.pumpAndSettle();
    expect(find.text('전체 화면 본문'), findsNothing);
  });

  testWidgets('시스템 뒤로가기(이전) 동작 시 열려 있는 팝업이 닫힌다', (tester) async {
    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final dietContext = tester.element(find.byType(DietTab));
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 0.6,
        builder: (_, _) => const Center(child: Text('뒤로가기 테스트')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('뒤로가기 테스트'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('뒤로가기 테스트'), findsNothing);
  });

  testWidgets('상단 얇은 드래그 바를 위로 드래그하면 상태바 직전까지 확장되고, 아래로 드래그하면 닫힌다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 40);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final dietContext = tester.element(find.byType(DietTab));
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 0.5,
        title: '드래그 테스트',
        builder: (_, _) => const Center(child: Text('드래그 본문')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('plate_popup_drag_handle')), findsNothing);

    // 좌측 X 버튼과 중앙 정렬 제목 확인
    final closeCenter =
        tester.getCenter(find.byKey(const Key('plate_popup_close')));
    final titleCenter = tester.getCenter(find.text('드래그 테스트'));
    expect(closeCenter.dx, lessThan(80));
    expect(titleCenter.dx, closeTo(180, 1.0));

    // 위로 드래그 -> 상태바(40px) 직전까지 확장, 상단 라운딩 유지
    await tester.drag(
      find.byKey(const Key('plate_popup_drag_area')),
      const Offset(0, -320),
    );
    await tester.pumpAndSettle();

    final expandedSheet = tester.widget<Material>(
      find.byKey(const Key('plate_popup_sheet')),
    );
    expect(
      expandedSheet.borderRadius,
      const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusLg)),
    );
    expect(
      tester.getSize(find.byKey(const Key('plate_popup_sheet'))).height,
      closeTo(740, 1.0),
    );
    expect(
      tester.getRect(find.byKey(const Key('plate_popup_sheet'))).top,
      closeTo(40, 1.0),
    );

    // 다시 부분 높이 팝업으로 열어서 아래로 드래그 -> 최상단 팝업만 닫히고 아래 팝업은 유지
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 0.5,
        title: '닫기 테스트',
        builder: (_, _) => const Center(child: Text('닫기 본문')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const Key('plate_popup_drag_area')).last,
      const Offset(0, 250),
    );
    await tester.pumpAndSettle();

    expect(find.text('닫기 본문'), findsNothing);
    expect(find.text('드래그 본문'), findsOneWidget);
  });

  testWidgets('팝업 내에서 새 팝업을 열면 별도의 독립 시트가 스택에 쌓이고 닫을 때 아래 팝업이 유지된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final dietContext = tester.element(find.byType(DietTab));
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 0.5,
        title: '첫 번째 팝업',
        builder: (_, _) => const Center(child: Text('첫 번째 본문')),
      ),
    );
    await tester.pumpAndSettle();

    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 0.85,
        title: '두 번째 팝업',
        builder: (_, _) => const Center(child: Text('두 번째 본문')),
      ),
    );
    await tester.pumpAndSettle();

    // 독립된 두 개의 시트가 동시에 스택에 존재
    expect(find.byKey(const Key('plate_popup_sheet')), findsNWidgets(2));
    expect(find.text('첫 번째 본문'), findsOneWidget);
    expect(find.text('두 번째 본문'), findsOneWidget);

    // 최상단 팝업 닫기 -> 두 번째 팝업만 제거되고 첫 번째 팝업은 유지
    await tester.tap(find.byKey(const Key('plate_popup_close')).last);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('plate_popup_sheet')), findsOneWidget);
    expect(find.text('두 번째 본문'), findsNothing);
    expect(find.text('첫 번째 본문'), findsOneWidget);

    // 시스템 뒤로가기 -> 남은 첫 번째 팝업도 닫힘
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('plate_popup_sheet')), findsNothing);
    expect(find.text('첫 번째 본문'), findsNothing);
  });

  testWidgets('하단 팝업과 사이드 팝업이 동시에 열려 있을 때 시스템 뒤로가기는 사이드 팝업만 먼저 닫는다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final dietContext = tester.element(find.byType(DietTab));
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 0.5,
        title: '하단 팝업',
        builder: (_, _) => const Center(child: Text('하단 본문')),
      ),
    );
    PlateSidePopupScope.of(dietContext).open(
      PlateSidePopupRequest(
        title: '사이드 팝업',
        builder: (_, _) => const Center(child: Text('사이드 본문')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('하단 본문'), findsOneWidget);
    expect(find.text('사이드 본문'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('사이드 본문'), findsNothing);
    expect(find.text('하단 본문'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('하단 본문'), findsNothing);
  });

  testWidgets('팝업 내 아래로 스크롤 가능하면 스크롤 시 전체화면으로 확장되고, 스크롤 불가 시 확장되지 않는다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 40);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final dietContext = tester.element(find.byType(DietTab));

    // 1. 데이터가 적은(스크롤 불가) 팝업: 위로 드래그해도 확장되지 않음
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 0.5,
        title: '짧은 목록',
        builder: (_, _) => ListView(
          children: const [
            SizedBox(height: 60, child: Center(child: Text('단일 항목'))),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    final shortInitialHeight =
        tester.getSize(find.byKey(const Key('plate_popup_sheet'))).height;
    await tester.drag(find.text('단일 항목'), const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const Key('plate_popup_sheet'))).height,
      closeTo(shortInitialHeight, 1.0),
    );

    await tester.tap(find.byKey(const Key('plate_popup_close')));
    await tester.pumpAndSettle();

    // 2. 데이터가 많은(스크롤 가능) 팝업: 아래로 스크롤 시 상태바 직전 최대 높이로 자동 확장
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 0.5,
        title: '긴 목록',
        builder: (_, _) => ListView.builder(
          itemCount: 30,
          itemBuilder: (_, index) => SizedBox(
            height: 56,
            child: Center(child: Text('항목 $index')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.text('항목 2'), const Offset(0, -240));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const Key('plate_popup_sheet'))).height,
      closeTo(740, 1.0),
    );
    expect(
      tester.getRect(find.byKey(const Key('plate_popup_sheet'))).top,
      closeTo(40, 1.0),
    );
  });

  testWidgets('팝업 내 상단 끝에서 위로 스크롤 시도하면 아래로 내려가며 닫힌다', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 40);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final dietContext = tester.element(find.byType(DietTab));
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 0.5,
        title: '상단 스크롤 닫기',
        builder: (_, _) => ListView.builder(
          itemCount: 30,
          itemBuilder: (_, index) => SizedBox(
            height: 56,
            child: Center(child: Text('목록 $index')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 스크롤이 최상단(pixels == 0)인 상태에서 아래로 드래그 -> 팝업이 닫힘
    await tester.drag(find.text('목록 1'), const Offset(0, 260));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plate_popup_sheet')), findsNothing);
    expect(find.text('목록 1'), findsNothing);
  });

  testWidgets('팝업 확장 중 내부 스크롤 오프셋이 보정되어 블럭이 손가락과 1:1 속도로 이동한다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 40);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    final dietContext = tester.element(find.byType(DietTab));
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        heightFactor: 0.5,
        title: '확장 속도 테스트',
        builder: (_, _) => ListView.builder(
          controller: scrollController,
          itemCount: 30,
          itemBuilder: (_, index) => SizedBox(
            height: 56,
            child: Center(child: Text('속도 항목 $index')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final initialSheetHeight =
        tester.getSize(find.byKey(const Key('plate_popup_sheet'))).height;

    final gesture =
        await tester.startGesture(tester.getCenter(find.text('속도 항목 1')));
    // 터치 슬롭을 먼저 넘겨 스크롤 드래그를 시작한 뒤 100px 이동 측정
    await gesture.moveBy(const Offset(0, -24));
    await tester.pump();
    final baseSheetHeight =
        tester.getSize(find.byKey(const Key('plate_popup_sheet'))).height;
    final baseItemTop = tester.getTopLeft(find.text('속도 항목 1')).dy;

    await gesture.moveBy(const Offset(0, -100));
    await tester.pump();

    final movedSheetHeight =
        tester.getSize(find.byKey(const Key('plate_popup_sheet'))).height;
    final movedItemTop = tester.getTopLeft(find.text('속도 항목 1')).dy;
    final sheetGrow = movedSheetHeight - baseSheetHeight;
    final itemShiftUp = baseItemTop - movedItemTop;

    // 100px 이동 시 팝업도 약 100px 커지고 내부 오프셋은 0 근처로 보정되어 블럭이 1:1 속도로 이동
    expect(movedSheetHeight, greaterThan(initialSheetHeight + 40));
    expect(sheetGrow, closeTo(100.0, 2.0));
    expect(scrollController.offset, closeTo(0.0, 2.0));
    expect(itemShiftUp, closeTo(sheetGrow, 2.0));

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('MealActionPopup(fitContent+Clamping) 본문을 아래로 드래그하면 팝업이 닫힌다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 40);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    final entry = MealEntry(
      id: 'action_close_1',
      date: '2026-12-20',
      name: '닭가슴살 도시락',
      calories: 420,
      carbs: 40,
      protein: 35,
      fat: 12,
      loggedAt: DateTime(2026, 12, 20, 12, 30),
    );

    final dietContext = tester.element(find.byType(DietTab));
    PlatePopupScope.of(dietContext).open(
      PlatePopupRequest(
        fitContent: true,
        allowExpand: false,
        title: entry.name,
        builder: (_, close) => MealActionPopup(
          entry: entry,
          settings: DietSettings(),
          onEdit: () {},
          onDelete: () {},
          onAddToFavorites: () async {},
          onAddToDiet: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('meal_action_nutrition_table')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('meal_action_nutrition_table')),
      const Offset(0, 220),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('plate_popup_sheet')), findsNothing);
    expect(find.byKey(const Key('meal_action_nutrition_table')), findsNothing);
  });
}
