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
  testWidgets('PlateToast.show가 전역 캡슐 토스트를 표시하고 교체 및 자동 닫힘이 동작한다',
      (tester) async {
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    PlateToast.show(
      '저장되었습니다',
      duration: const Duration(milliseconds: 500),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('plate_toast_capsule')), findsOneWidget);
    expect(find.text('저장되었습니다'), findsOneWidget);
    final toastRect =
        tester.getRect(find.byKey(const Key('plate_toast_capsule')));
    expect(toastRect.top, lessThan(120));

    // 새 메시지로 즉시 교체
    PlateToast.success(
      '완료되었습니다',
      duration: const Duration(milliseconds: 500),
    );
    await tester.pump();
    expect(find.text('저장되었습니다'), findsNothing);
    expect(find.text('완료되었습니다'), findsOneWidget);

    // 지정된 시간 경과 후 자동 닫힘
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    final opacity = tester.widget<AnimatedOpacity>(
      find.ancestor(
        of: find.byKey(const Key('plate_toast_capsule')),
        matching: find.byType(AnimatedOpacity),
      ),
    );
    expect(opacity.opacity, 0.0);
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

    // 메모리 로그 추가 시 실시간 표시 + 텍스트 선택 가능 + 전체 복사
    AppLogger.info('테스트 로그 기록');
    await tester.pumpAndSettle();
    expect(find.text('테스트 로그 기록'), findsOneWidget);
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

    // 비우기 버튼으로 초기화
    await tester.tap(find.byKey(const Key('log_clear_btn')));
    await tester.pumpAndSettle();
    expect(find.text('기록된 로그가 없습니다'), findsOneWidget);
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
            currentSettings: DietSettings(targetCalories: 2500),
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
    expect(fakeStorage.savedContent, contains('"targetCalories": 2500'));
    expect(find.text('백업 파일을 저장했습니다'), findsOneWidget);

    // 가져오기 -> 확인 다이얼로그 승인 후 복원 및 토스트 표시
    fakeStorage.fileToPick = fakeStorage.savedContent;
    await tester.tap(find.byKey(const Key('backup_import_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('backup_import_confirm')), findsOneWidget);
    await tester.tap(find.byKey(const Key('backup_import_confirm')));
    await tester.pumpAndSettle();

    expect(restoredSettings, isNotNull);
    expect(restoredSettings!.targetCalories, 2500);
    expect(find.text('복원 완료 (날짜 0일, 식사 0건)'), findsOneWidget);
  });
}
