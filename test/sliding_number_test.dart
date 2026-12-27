import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/components/common/sliding_number.dart';

void main() {
  testWidgets('SlidingNumber는 천 단위 구분자·접두사·접미사를 포함해 렌더링하고 Semantics 라벨을 제공한다',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SlidingNumber(
              value: 2000,
              suffix: 'kcal',
            ),
          ),
        ),
      ),
    );

    expect(
      find.bySemanticsLabel('2,000kcal'),
      findsOneWidget,
    );
    expect(find.text(','), findsOneWidget);
    expect(find.text('kcal'), findsOneWidget);
  });

  testWidgets('SlidingNumber는 decimalPlaces 지정 시 소수점 포맷을 지원한다',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SlidingNumber(
              value: 18.54,
              decimalPlaces: 1,
              suffix: 'g',
            ),
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('18.5g'), findsOneWidget);
    expect(find.text('.'), findsOneWidget);
    expect(find.text('g'), findsOneWidget);
  });

  testWidgets('SlidingNumber는 자릿수 증가·감소 경계에서도 레이아웃 오류 없이 전환되고 퇴장 슬롯을 정리한다',
      (tester) async {
    Future<void> pumpValue(num val) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SlidingNumber(
                value: val,
                suffix: 'kcal',
              ),
            ),
          ),
        ),
      );
    }

    await pumpValue(99);
    expect(find.bySemanticsLabel('99kcal'), findsOneWidget);
    expect(find.text(','), findsNothing);

    await pumpValue(100);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('100kcal'), findsOneWidget);

    await pumpValue(1000);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('1,000kcal'), findsOneWidget);
    expect(find.text(','), findsOneWidget);

    await pumpValue(99);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('99kcal'), findsOneWidget);
    expect(find.text(','), findsNothing);

    await pumpValue(0);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('0kcal'), findsOneWidget);
  });

  testWidgets('SlidingNumber는 모션 축소(disableAnimations) 설정 시 즉시 값을 반영한다',
      (tester) async {
    Future<void> pumpValue(num val) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: Center(
                child: SlidingNumber(
                  value: val,
                  prefix: '+',
                  suffix: 'kcal',
                ),
              ),
            ),
          ),
        ),
      );
    }

    await pumpValue(50);
    expect(find.bySemanticsLabel('+50kcal'), findsOneWidget);

    await pumpValue(1250);
    expect(find.bySemanticsLabel('+1,250kcal'), findsOneWidget);
    expect(find.text(','), findsOneWidget);
  });
}
