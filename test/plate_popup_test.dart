import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/app.dart';
import 'package:plate_app/components/common/plate_popup.dart';
import 'package:plate_app/components/common/plate_side_popup.dart';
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

    expect(find.byKey(const Key('plate_popup_drag_handle')), findsOneWidget);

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
}
