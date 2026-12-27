import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/services/preferences_service.dart';
import 'package:plate_app/services/wakelock_service.dart';
import 'package:plate_app/state/screen_awake_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWakelockService implements WakelockService {
  final List<bool> calls = [];

  @override
  Future<void> setEnabled(bool enabled) async {
    calls.add(enabled);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'ScreenAwakeController는 설정이 켜져 있고 운동 탭이 포그라운드에 있을 때만 WakeLock을 활성화한다',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final fakeWakelock = _FakeWakelockService();

    final controller = ScreenAwakeController(
      wakelockService: fakeWakelock,
      preferences: prefs,
    );

    expect(controller.isEnabled, isFalse);
    expect(controller.isWorkoutTabActive, isFalse);
    expect(controller.isWakelockActive, isFalse);

    // 운동 탭이 아닐 때 설정을 켜도 WakeLock은 켜지지 않음
    await controller.toggle();
    expect(controller.isEnabled, isTrue);
    expect(prefs.getBool(PreferenceKeys.keepScreenOn), isTrue);
    expect(controller.isWakelockActive, isFalse);
    expect(fakeWakelock.calls, isEmpty);

    // 운동 탭으로 진입하면 WakeLock 활성화
    await controller.setWorkoutTabActive(true);
    expect(controller.isWakelockActive, isTrue);
    expect(fakeWakelock.calls.last, isTrue);

    // 백그라운드(paused)로 전환되면 화면이 꺼질 수 있도록 false 호출
    controller.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(controller.isWakelockActive, isFalse);
    expect(fakeWakelock.calls.last, isFalse);

    // 포그라운드(resumed)로 복귀하면 운동 탭이므로 다시 활성화 (직렬화 루프 microtask 완료 대기)
    controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);
    expect(controller.isWakelockActive, isTrue);
    expect(fakeWakelock.calls.last, isTrue);

    // 운동 탭을 벗어나면 즉시 비활성화되며 포그라운드 복귀 시에도 켜지지 않음
    await controller.setWorkoutTabActive(false);
    expect(controller.isWakelockActive, isFalse);
    expect(fakeWakelock.calls.last, isFalse);

    controller.didChangeAppLifecycleState(AppLifecycleState.paused);
    controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(controller.isWakelockActive, isFalse);
    expect(fakeWakelock.calls.last, isFalse);

    controller.dispose();
  });
}
