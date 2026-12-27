import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/components/common/plate_switch.dart';

Positioned _thumbPositioned(WidgetTester tester) {
  final thumbScale = find.byKey(const Key('plate_switch_thumb_scale'));
  return tester.widget<Positioned>(
    find.ancestor(of: thumbScale, matching: find.byType(Positioned)).first,
  );
}

double _thumbScaleX(WidgetTester tester) {
  final transform = tester.widget<Transform>(
    find.byKey(const Key('plate_switch_thumb_scale')),
  );
  return transform.transform.storage[0];
}

double _thumbScaleY(WidgetTester tester) {
  final transform = tester.widget<Transform>(
    find.byKey(const Key('plate_switch_thumb_scale')),
  );
  return transform.transform.storage[5];
}

void main() {
  Widget wrap(Widget child, {bool disableAnimations = false}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(
          body: Center(child: child),
        ),
      ),
    );
  }

  testWidgets('탭 토글 시 썸이 오버슈트 없이 이동하고 복귀한다', (tester) async {
    var value = false;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => PlateSwitch(
            value: value,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );

    expect(_thumbPositioned(tester).left, 0.0);
    expect(_thumbPositioned(tester).width, 20.0);

    // 상하 여백이 정확히 3.0px씩 대칭인지 검증 (border 1.0 + padding 2.0)
    final trackRect = tester.getRect(find.byType(AnimatedContainer).first);
    final thumbRect = tester.getRect(find.byKey(const Key('plate_switch_thumb')));
    expect(thumbRect.top - trackRect.top, closeTo(3.0, 0.01));
    expect(trackRect.bottom - thumbRect.bottom, closeTo(3.0, 0.01));

    await tester.tap(find.byType(PlateSwitch));
    await tester.pump();

    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      final left = _thumbPositioned(tester).left!;
      expect(left, lessThanOrEqualTo(20.0 + 0.001));
    }

    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(_thumbPositioned(tester).left, closeTo(20.0, 0.01));

    await tester.tap(find.byType(PlateSwitch));
    await tester.pumpAndSettle();
    expect(value, isFalse);
    expect(_thumbPositioned(tester).left, closeTo(0.0, 0.01));
  });

  testWidgets('누르고 있는 동안 먼 쪽 끝을 고정한 채 썸이 늘어난다', (tester) async {
    var value = false;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => PlateSwitch(
            value: value,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );

    // OFF 상태에서 누름: 왼쪽(0.0) 고정, 너비 확장
    final gestureOff =
        await tester.startGesture(tester.getCenter(find.byType(PlateSwitch)));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 60));
    final offPos = _thumbPositioned(tester);
    expect(offPos.left, closeTo(0.0, 0.01));
    expect(offPos.width!, greaterThan(20.0));

    await gestureOff.up();
    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(_thumbPositioned(tester).width, closeTo(20.0, 0.01));

    // ON 상태에서 누름: 오른쪽(40.0) 고정, left 이동 + 너비 확장
    final gestureOn =
        await tester.startGesture(tester.getCenter(find.byType(PlateSwitch)));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 60));
    final onPos = _thumbPositioned(tester);
    expect(onPos.width!, greaterThan(20.0));
    expect(onPos.left!, lessThan(20.0));
    expect(onPos.left! + onPos.width!, closeTo(40.0, 0.05));

    await gestureOn.up();
    await tester.pumpAndSettle();
    expect(value, isFalse);
    expect(_thumbPositioned(tester).width, closeTo(20.0, 0.01));
  });

  testWidgets('토글 이동 시 관성 스쿼시·스트레치가 동작하고, 길게 누른 뒤 해제 시에는 scaleX 이중 확장을 생략한다',
      (tester) async {
    var value = false;
    late StateSetter outerSetState;

    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) {
            outerSetState = setState;
            return PlateSwitch(
              value: value,
              onChanged: (next) => setState(() => value = next),
            );
          },
        ),
      ),
    );

    // 1. 프로그래밍 방식 변경 -> scaleX > 1.0 && scaleY < 1.0
    outerSetState(() => value = true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(_thumbScaleX(tester), greaterThan(1.0));
    expect(_thumbScaleY(tester), lessThan(1.0));

    await tester.pumpAndSettle();
    expect(_thumbScaleX(tester), closeTo(1.0, 0.001));
    expect(_thumbScaleY(tester), closeTo(1.0, 0.001));

    // 2. 빠른 탭 토글 -> scaleX > 1.0 && scaleY < 1.0
    await tester.tap(find.byType(PlateSwitch));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(_thumbScaleX(tester), greaterThan(1.0));
    expect(_thumbScaleY(tester), lessThan(1.0));

    await tester.pumpAndSettle();
    expect(value, isFalse);
    expect(_thumbScaleX(tester), closeTo(1.0, 0.001));
    expect(_thumbScaleY(tester), closeTo(1.0, 0.001));

    // 3. 길게 눌러 이미 늘어난 뒤 해제 -> 이중 scaleX 확장 방지, scaleY 스쿼시만 적용
    final holdGesture =
        await tester.startGesture(tester.getCenter(find.byType(PlateSwitch)));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 120));
    expect(_thumbPositioned(tester).width!, greaterThan(20.0 + 5.5 * 0.45));

    await holdGesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(_thumbScaleX(tester), closeTo(1.0, 0.001));
    expect(_thumbScaleY(tester), lessThan(1.0));

    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(_thumbScaleX(tester), closeTo(1.0, 0.001));
    expect(_thumbScaleY(tester), closeTo(1.0, 0.001));
  });

  testWidgets('모션 축소 활성화 시 스트레치 없이 즉시 스냅된다', (tester) async {
    var value = false;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => PlateSwitch(
            value: value,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
        disableAnimations: true,
      ),
    );

    final gesture =
        await tester.startGesture(tester.getCenter(find.byType(PlateSwitch)));
    await tester.pump(const Duration(milliseconds: 50));
    expect(_thumbPositioned(tester).width, 20.0);

    await gesture.up();
    await tester.pump();
    expect(value, isTrue);
    expect(_thumbPositioned(tester).left, 20.0);
    expect(_thumbScaleX(tester), 1.0);
  });

  testWidgets('비활성 상태에서는 탭을 무시하고 스트레치하지 않으며 label을 표시한다', (tester) async {
    await tester.pumpWidget(
      wrap(
        const PlateSwitch(
          value: false,
          onChanged: null,
          label: '알림 허용',
        ),
      ),
    );

    expect(find.text('알림 허용'), findsOneWidget);

    final gesture =
        await tester.startGesture(tester.getCenter(find.byType(PlateSwitch)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_thumbPositioned(tester).width, 20.0);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_thumbPositioned(tester).left, 0.0);
  });
}
