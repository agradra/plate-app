import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/app.dart';
import 'package:plate_app/components/common/plate_toast.dart';
import 'package:plate_app/components/settings/data_backup_card.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/services/app_logger.dart';
import 'package:plate_app/services/backup_file_storage.dart';
import 'package:plate_app/services/diet_backup_service.dart';
import 'package:plate_app/tabs/settings_tab.dart';
import 'package:plate_app/theme/app_colors.dart';

class _FakeBackupFileStorage extends BackupFileStorage {
  String? savedFileName;
  String? savedContent;
  String? fileToPick;

  @override
  Future<String?> saveJsonFile({
    required String fileName,
    required String content,
  }) async {
    savedFileName = fileName;
    savedContent = content;
    return '/tmp/$fileName';
  }

  @override
  Future<String?> pickJsonFile() async {
    return fileToPick;
  }
}

void main() {
  testWidgets('PlateToast.show가 전역 캡슐 토스트를 표시하고 다중 스택(최대 3개) 및 자동 닫힘이 동작한다',
      (tester) async {
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    PlateToast.show(
      '저장되었습니다',
      duration: const Duration(milliseconds: 1500),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('plate_toast_capsule')), findsOneWidget);
    expect(find.byKey(const Key('plate_toast_dot')), findsOneWidget);
    expect(find.text('저장되었습니다'), findsOneWidget);
    final capsuleContainer = tester.widget<Container>(
      find.byKey(const Key('plate_toast_capsule')),
    );
    final capsuleDecoration = capsuleContainer.decoration! as BoxDecoration;
    expect(capsuleDecoration.border, isNull);
    final dotRect = tester.getRect(find.byKey(const Key('plate_toast_dot')));
    final rect1 = tester.getRect(find.text('저장되었습니다'));
    expect(dotRect.right, lessThanOrEqualTo(rect1.left));
    expect(rect1.top, lessThan(120));

    // 동시에 두 번째 토스트를 띄우면 최신 토스트가 위에 쌓인다
    PlateToast.success(
      '완료되었습니다',
      duration: const Duration(milliseconds: 1500),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('저장되었습니다'), findsOneWidget);
    expect(find.text('완료되었습니다'), findsOneWidget);
    final rect2 = tester.getRect(find.text('완료되었습니다'));
    final rect1After = tester.getRect(find.text('저장되었습니다'));
    expect(rect2.top, lessThan(rect1After.top));

    // 4개까지 연속 호출해도 최대 3개까지만 유지된다
    PlateToast.warning(
      '세 번째 알림',
      duration: const Duration(milliseconds: 1500),
    );
    PlateToast.error(
      '네 번째 알림',
      duration: const Duration(milliseconds: 1500),
    );
    await tester.pumpAndSettle();
    expect(find.text('네 번째 알림'), findsOneWidget);
    expect(find.text('세 번째 알림'), findsOneWidget);
    expect(find.text('완료되었습니다'), findsOneWidget);
    expect(find.text('저장되었습니다'), findsNothing);

    // 지정된 시간 경과 후 자동 닫힘
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();
    expect(find.text('네 번째 알림'), findsNothing);
    expect(find.text('세 번째 알림'), findsNothing);
    expect(find.text('완료되었습니다'), findsNothing);
  });

  testWidgets('토스트를 좌우로 스와이프하면 해당 토스트만 즉시 닫힌다', (tester) async {
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    PlateToast.show(
      '첫 번째 토스트',
      duration: const Duration(seconds: 5),
    );
    PlateToast.success(
      '두 번째 토스트',
      duration: const Duration(seconds: 5),
    );
    await tester.pumpAndSettle();

    expect(find.text('첫 번째 토스트'), findsOneWidget);
    expect(find.text('두 번째 토스트'), findsOneWidget);

    // 오른쪽 스와이프로 상단 토스트 닫기
    await tester.drag(find.text('두 번째 토스트'), const Offset(140, 0));
    await tester.pumpAndSettle();
    expect(find.text('두 번째 토스트'), findsNothing);
    expect(find.text('첫 번째 토스트'), findsOneWidget);

    // 왼쪽 스와이프로 남은 토스트 닫기
    await tester.drag(find.text('첫 번째 토스트'), const Offset(-140, 0));
    await tester.pumpAndSettle();
    expect(find.text('첫 번째 토스트'), findsNothing);
  });

  testWidgets('토스트 경계에 타입 색상 발광 그림자가 적용되고 펄스 깜빡임 애니메이션이 동작한다',
      (tester) async {
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    PlateToast.success(
      '발광 토스트',
      duration: const Duration(seconds: 3),
    );
    await tester.pump();

    double readGlowAlpha() {
      final container = tester.widget<Container>(
        find.byKey(const Key('plate_toast_capsule')),
      );
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.border, isNull);
      final shadows = decoration.boxShadow!;
      expect(shadows.length, 3);
      final glowShadow = shadows[1];
      expect(glowShadow.color.r, closeTo(AppColors.accent.r, 0.01));
      expect(glowShadow.color.g, closeTo(AppColors.accent.g, 0.01));
      expect(glowShadow.color.b, closeTo(AppColors.accent.b, 0.01));
      return glowShadow.color.a;
    }

    // 1차 발광 피크(~211ms) -> 어두워짐(~442ms) -> 2차 발광 피크(~691ms)
    expect(
      find.ancestor(
        of: find.byKey(const Key('plate_toast_capsule')),
        matching: find.byType(SizeTransition),
      ),
      findsNothing,
    );
    await tester.pump(const Duration(milliseconds: 210));
    final peak1 = readGlowAlpha();
    await tester.pump(const Duration(milliseconds: 230));
    final dip = readGlowAlpha();
    await tester.pump(const Duration(milliseconds: 250));
    final peak2 = readGlowAlpha();

    expect(peak1, greaterThan(dip));
    expect(peak2, greaterThan(dip));
  });

  testWidgets('설정 탭에서 로그 카드를 누르면 로그 창 팝업이 열리고 메모리 로그가 표시 및 초기화된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(AppLogger.clear);
    addTearDown(PlateToast.reset);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') return null;
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_tab_settings')));
    await tester.pumpAndSettle();

    final logCardFinder = find.byKey(const Key('settings_log_card'));
    await tester.scrollUntilVisible(
      logCardFinder,
      200,
      scrollable: find
          .descendant(
            of: find.byType(SettingsTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();

    await tester.tap(logCardFinder);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('log_viewer_popup')), findsOneWidget);
    expect(find.text('기록된 로그가 없습니다'), findsOneWidget);

    // 메모리 로그 추가 시 실시간 표시 + 텍스트 선택 가능 + 상세 JSON 펼치기 + 전체 복사
    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments as Map?;
        copiedText = args?['text']?.toString();
      }
      return null;
    });

    AppLogger.info(
      '테스트 로그 기록',
      detail: '{\n  "status": 200,\n  "ok": true\n}',
    );
    await tester.pumpAndSettle();
    expect(find.text('테스트 로그 기록'), findsOneWidget);
    expect(find.text('1/100'), findsOneWidget);
    expect(find.text('상세 ▾'), findsOneWidget);
    expect(find.textContaining('"status": 200'), findsNothing);

    await tester.tap(find.text('테스트 로그 기록'));
    await tester.pumpAndSettle();
    expect(find.text('접기 ▴'), findsOneWidget);
    expect(find.textContaining('"status": 200'), findsOneWidget);

    expect(
      find.descendant(
        of: find.byKey(const Key('log_viewer_popup')),
        matching: find.byType(SelectionArea),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('log_copy_all_btn')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('로그를 복사했습니다'), findsOneWidget);
    expect(copiedText, contains('테스트 로그 기록'));
    expect(copiedText, contains('"status": 200'));

    // 비우기 버튼으로 초기화
    await tester.tap(find.byKey(const Key('log_clear_btn')));
    await tester.pumpAndSettle();
    expect(find.text('기록된 로그가 없습니다'), findsOneWidget);
  });

  test('AppLogger는 최대 100건 FIFO 큐를 유지하고 JSON 내 대용량 base64를 축약한다', () {
    AppLogger.clear();
    addTearDown(AppLogger.clear);

    for (var i = 1; i <= 120; i++) {
      AppLogger.info('log #$i');
    }
    expect(AppLogger.entries.length, AppLogger.maxEntries);
    expect(AppLogger.entries.length, 100);
    expect(AppLogger.entries.first.message, 'log #21');
    expect(AppLogger.entries.last.message, 'log #120');

    final formatted = AppLogger.formatJsonForLog(
      '{"inlineData":{"mimeType":"image/jpeg","data":"${'A' * 400}"}}',
    );
    expect(formatted, contains('\n'));
    expect(formatted, contains('<base64 400 chars>'));
    expect(formatted, isNot(contains('A' * 400)));
  });

  testWidgets('DataBackupCard는 JSON 파일로 저장하고 선택된 JSON 파일에서 복원한다',
      (tester) async {
    addTearDown(PlateToast.reset);
    addTearDown(AppLogger.clear);

    final fakeStorage = _FakeBackupFileStorage();
    DietSettings? restoredSettings;

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            PlateToastHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: DataBackupCard(
            getCurrentSettings: () =>
                DietSettings(minCalories: 2400, maxCalories: 2500),
            onRestoreSettings: (s) => restoredSettings = s,
            backupService: const DietBackupService(),
            fileStorage: fakeStorage,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 내보내기 -> .json 파일 저장 및 토스트 표시
    await tester.tap(find.byKey(const Key('backup_export_btn')));
    await tester.pumpAndSettle();

    expect(fakeStorage.savedFileName, startsWith('plate_backup_'));
    expect(fakeStorage.savedFileName, endsWith('.json'));
    expect(fakeStorage.savedContent, contains('"maxCalories": 2500'));
    expect(find.text('백업 파일을 저장했습니다'), findsOneWidget);

    // 가져오기 -> 확인 다이얼로그 승인 후 복원 및 토스트 표시
    fakeStorage.fileToPick = fakeStorage.savedContent;
    await tester.tap(find.byKey(const Key('backup_import_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('backup_import_confirm')), findsOneWidget);
    await tester.tap(find.byKey(const Key('backup_import_confirm')));
    await tester.pumpAndSettle();

    expect(restoredSettings, isNotNull);
    expect(restoredSettings!.maxCalories, 2500);
    expect(find.text('복원 완료 (날짜 0일, 식사 0건)'), findsOneWidget);
  });

  testWidgets('DataBackupCard 식단 데이터 초기화 버튼은 확인 후 설정을 기본값으로 초기화한다',
      (tester) async {
    addTearDown(PlateToast.reset);
    addTearDown(AppLogger.clear);

    DietSettings? resetTo;
    var restoredCallbackCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            PlateToastHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: DataBackupCard(
            getCurrentSettings: () =>
                DietSettings(minCalories: 2400, maxCalories: 2600),
            onRestoreSettings: (_) {},
            onResetSettings: (s) => resetTo = s,
            onDataRestored: () async => restoredCallbackCalled = true,
            backupService: const DietBackupService(),
            fileStorage: _FakeBackupFileStorage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('backup_reset_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('backup_reset_confirm')), findsOneWidget);
    await tester.tap(find.byKey(const Key('backup_reset_confirm')));
    await tester.pumpAndSettle();

    expect(resetTo, isNotNull);
    expect(resetTo!.minCalories, DietSettings.defaultMinCalories);
    expect(resetTo!.maxCalories, DietSettings.defaultMaxCalories);
    expect(restoredCallbackCalled, isTrue);
    expect(find.text('식단 데이터를 초기화했습니다'), findsOneWidget);
  });
}
