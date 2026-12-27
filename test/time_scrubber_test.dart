import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/components/common/time_scrubber.dart';

void main() {
  testWidgets('TimeScrubber 드래그 시 15분 스텝에 스냅되고 0시↔23시 랩어라운드와 햅틱이 동작한다',
      (tester) async {
    final hapticCalls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        hapticCalls.add('${call.arguments}');
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    int currentMinutes = 15; // 12:15 AM
    final committed = <int>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: TimeScrubber(
                key: const Key('test_scrubber'),
                minutes: currentMinutes,
                stepMinutes: 15,
                momentum: 0,
                onChanged: (value) {
                  currentMinutes = value;
                  committed.add(value);
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(find.byKey(const Key('test_scrubber'))).value,
      '12:15 AM',
    );

    // 우측으로 90px 드래그 (pxPerMinute=2.0 -> -45분 -> 전날 11:30 PM = 1410분으로 랩어라운드)
    final ruler = find.descendant(
      of: find.byKey(const Key('test_scrubber')),
      matching: find.byType(CustomPaint),
    ).first;
    await tester.drag(ruler, const Offset(90, 0));
    await tester.pumpAndSettle();

    expect(committed, isNotEmpty);
    expect(currentMinutes % 15, 0);
    expect(currentMinutes, greaterThanOrEqualTo(22 * 60));
    expect(hapticCalls, isNotEmpty);
  });

  testWidgets('TimeScrubber 리드아웃 높이가 시간 변경 시에도 고정되고 AM/PM이 수평 정렬된다',
      (tester) async {
    Future<double> pumpAtMinutes(int minutes) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: TimeScrubber(
                  minutes: minutes,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final readoutFinder = find.byKey(const Key('time_scrubber_readout'));
      final readoutRect = tester.getRect(readoutFinder);
      final merRect = tester.getRect(find.textContaining(RegExp(r'^(AM|PM)$')));
      expect(readoutRect.height, lessThan(56));
      expect((merRect.center.dy - readoutRect.center.dy).abs(), lessThan(8));
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.byType(ShaderMask),
        ),
        findsNothing,
      );
      return readoutRect.height;
    }

    final h0 = await pumpAtMinutes(0); // 12:00 AM
    final h1 = await pumpAtMinutes(4 * 60 + 30); // 4:30 AM
    final h2 = await pumpAtMinutes(9 * 60 + 45); // 9:45 AM
    final h3 = await pumpAtMinutes(21 * 60 + 59); // 9:59 PM

    expect(h1, closeTo(h0, 0.1));
    expect(h2, closeTo(h0, 0.1));
    expect(h3, closeTo(h0, 0.1));
  });
}
