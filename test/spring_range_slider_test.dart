import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plate_app/components/common/spring_range_slider.dart';

void main() {
  testWidgets('SpringRangeSlider 탭 시 가까운 썸이 이동하고 onChanged/onChangeEnd가 호출된다',
      (tester) async {
    RangeValues? changed;
    RangeValues? ended;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 324, // trackWidth = 300 (inset 12 * 2)
              child: SpringRangeSlider(
                min: 0,
                max: 100,
                step: 1,
                values: const RangeValues(20, 80),
                onChanged: (v) => changed = v,
                onChangeEnd: (v) => ended = v,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final topLeft = tester.getTopLeft(find.byType(SpringRangeSlider));
    // inset 12 + track 10% (30) = 42 -> 10으로 스냅
    await tester.tapAt(topLeft + const Offset(42, 52));
    await tester.pumpAndSettle();

    expect(changed, const RangeValues(10, 80));
    expect(ended, const RangeValues(10, 80));
  });

  testWidgets('SpringRangeSlider 드래그 시 step 단위로 값이 갱신되고 범위를 유지한다',
      (tester) async {
    RangeValues current = const RangeValues(20, 80);
    RangeValues? ended;

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          return MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 324, // trackWidth = 300
                  child: SpringRangeSlider(
                    min: 0,
                    max: 100,
                    step: 5,
                    values: current,
                    onChanged: (v) => setState(() => current = v),
                    onChangeEnd: (v) => ended = v,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    final topLeft = tester.getTopLeft(find.byType(SpringRangeSlider));
    // 오른쪽 썸(80 -> 252px)에서 오른쪽으로 60px 드래그 -> 100
    await tester.timedDragFrom(
      topLeft + const Offset(252, 52),
      const Offset(60, 0),
      const Duration(milliseconds: 200),
    );
    await tester.pumpAndSettle();

    expect(current.start, 20);
    expect(current.end, 100);
    expect(ended, const RangeValues(20, 100));
  });

  testWidgets('겹친 썸(start == end)에서 오른쪽 드래그는 end, 왼쪽 드래그는 start를 이동한다',
      (tester) async {
    RangeValues current = const RangeValues(50, 50);

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          return MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 324, // trackWidth = 300
                  child: SpringRangeSlider(
                    min: 0,
                    max: 100,
                    step: 1,
                    values: current,
                    onChanged: (v) => setState(() => current = v),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    final topLeft = tester.getTopLeft(find.byType(SpringRangeSlider));
    final midPoint = topLeft + const Offset(162, 52);

    // 오른쪽으로 드래그 -> end 증가
    await tester.timedDragFrom(
      midPoint,
      const Offset(60, 0),
      const Duration(milliseconds: 200),
    );
    await tester.pumpAndSettle();
    expect(current.start, 50);
    expect(current.end, greaterThan(50));

    // 다시 50, 50으로 리셋 후 왼쪽 드래그 -> start 감소
    current = const RangeValues(50, 50);
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          return MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 324,
                  child: SpringRangeSlider(
                    min: 0,
                    max: 100,
                    step: 1,
                    values: current,
                    onChanged: (v) => setState(() => current = v),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.timedDragFrom(
      midPoint,
      const Offset(-60, 0),
      const Duration(milliseconds: 200),
    );
    await tester.pumpAndSettle();
    expect(current.start, lessThan(50));
    expect(current.end, 50);
  });

  testWidgets('enabled가 false면 탭·드래그를 무시한다', (tester) async {
    var called = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 324,
              child: SpringRangeSlider(
                min: 0,
                max: 100,
                values: const RangeValues(20, 80),
                enabled: false,
                onChanged: (_) => called = true,
                onChangeEnd: (_) => called = true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final topLeft = tester.getTopLeft(find.byType(SpringRangeSlider));
    await tester.tapAt(topLeft + const Offset(42, 52));
    await tester.timedDragFrom(
      topLeft + const Offset(252, 52),
      const Offset(-60, 0),
      const Duration(milliseconds: 200),
    );
    await tester.pumpAndSettle();

    expect(called, isFalse);
  });

  testWidgets('말풍선을 드래그 없이 탭하면 인라인 숫자 입력으로 확장되고 제출 시 값이 갱신된다',
      (tester) async {
    RangeValues current = const RangeValues(20, 80);
    RangeValues? ended;

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          return MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 324, // trackWidth = 300
                  child: SpringRangeSlider(
                    min: 0,
                    max: 100,
                    values: current,
                    unit: 'g',
                    minInputKey: const Key('test_min_input'),
                    maxInputKey: const Key('test_max_input'),
                    onChanged: (v) => setState(() => current = v),
                    onChangeEnd: (v) => ended = v,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('test_min_input')), findsNothing);
    final topLeft = tester.getTopLeft(find.byType(SpringRangeSlider));
    // 최소 말풍선 위치 (20 -> 12 + 60 = 72, y = 26)
    await tester.tapAt(topLeft + const Offset(72, 26));
    await tester.pumpAndSettle();

    final minField = find.byKey(const Key('test_min_input'));
    expect(minField, findsOneWidget);

    await tester.enterText(minField, '35');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('test_min_input')), findsNothing);
    expect(current, const RangeValues(35, 80));
    expect(ended, const RangeValues(35, 80));
  });

  testWidgets('병합된 말풍선을 탭하면 최소/최대 입력칸이 함께 열리고 정수·범위 외 입력은 차단된다',
      (tester) async {
    RangeValues current = const RangeValues(48, 52);

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          return MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 324, // trackWidth = 300
                  child: SpringRangeSlider(
                    min: 0,
                    max: 100,
                    values: current,
                    maxInputLimit: 80,
                    minInputKey: const Key('merged_min_input'),
                    maxInputKey: const Key('merged_max_input'),
                    onChanged: (v) => setState(() => current = v),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    final topLeft = tester.getTopLeft(find.byType(SpringRangeSlider));
    // 병합된 말풍선 중앙 (50 -> 12 + 150 = 162, y = 26)
    await tester.tapAt(topLeft + const Offset(162, 26));
    await tester.pumpAndSettle();

    final minField = find.byKey(const Key('merged_min_input'));
    final maxField = find.byKey(const Key('merged_max_input'));
    expect(minField, findsOneWidget);
    expect(maxField, findsOneWidget);

    // 소수/범위 초과 입력 차단 확인
    await tester.enterText(maxField, '95');
    expect(tester.widget<TextField>(maxField).controller!.text, isNot('95'));
    await tester.enterText(maxField, '60.5');
    expect(tester.widget<TextField>(maxField).controller!.text, isNot('60.5'));

    await tester.enterText(maxField, '70');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(current, const RangeValues(48, 70));
  });

  testWidgets('step이 5여도 직접 입력 시 5의 배수가 아닌 정수를 그대로 반영한다',
      (tester) async {
    RangeValues current = const RangeValues(20, 80);
    RangeValues? ended;

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          return MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 324, // trackWidth = 300
                  child: SpringRangeSlider(
                    min: 0,
                    max: 100,
                    step: 5,
                    values: current,
                    minInputKey: const Key('step5_min_input'),
                    onChanged: (v) => setState(() => current = v),
                    onChangeEnd: (v) => ended = v,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    final topLeft = tester.getTopLeft(find.byType(SpringRangeSlider));
    // 최소 말풍선 위치 (20 -> 12 + 60 = 72, y = 26)
    await tester.tapAt(topLeft + const Offset(72, 26));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('step5_min_input')), '37');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(current, const RangeValues(37, 80));
    expect(ended, const RangeValues(37, 80));
  });
}
