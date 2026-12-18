import 'package:material_ui/material_ui.dart';
import '../services/app_services.dart';
import '../services/preferences_service.dart';
import '../services/wakelock_service.dart';
import 'safe_change_notifier.dart';

/// 설정이 켜져 있고, 운동 탭이 활성화되어 있으며, 앱이 포그라운드 상태일 때만
/// 화면 켜짐 유지(WakeLock)를 적용하는 컨트롤러
class ScreenAwakeController extends ChangeNotifier
    with SafeChangeNotifier, WidgetsBindingObserver {
  ScreenAwakeController({
    WakelockService? wakelockService,
    PreferencesService? preferences,
    bool initialWorkoutTabActive = false,
  })  : _wakelockService = wakelockService ?? const PlatformWakelockService(),
        _preferences = preferences ??
            (AppServices.isInitialized
                ? AppServices.instance.preferences
                : null),
        _isWorkoutTabActive = initialWorkoutTabActive {
    _isEnabled = _preferences?.getBool(PreferenceKeys.keepScreenOn) ?? false;
    WidgetsBinding.instance.addObserver(this);
    _syncWakelock();
  }

  final WakelockService _wakelockService;
  final PreferencesService? _preferences;
  late bool _isEnabled;
  bool _isWorkoutTabActive;
  bool _isForeground = true;
  bool _lastAppliedWakelock = false;

  bool get isEnabled => _isEnabled;
  bool get isWorkoutTabActive => _isWorkoutTabActive;
  bool get isWakelockActive =>
      _isEnabled && _isWorkoutTabActive && _isForeground;

  Future<void> toggle() => setEnabled(!_isEnabled);

  Future<void> setEnabled(bool enabled) async {
    if (isDisposed || _isEnabled == enabled) return;

    _isEnabled = enabled;
    safeNotify();

    await _preferences?.setBool(PreferenceKeys.keepScreenOn, enabled);
    if (isDisposed) return;
    await _syncWakelock();
  }

  Future<void> setWorkoutTabActive(bool active) async {
    if (isDisposed || _isWorkoutTabActive == active) return;

    _isWorkoutTabActive = active;
    safeNotify();
    await _syncWakelock();
  }

  Future<void> _syncWakelock() async {
    if (isDisposed) return;
    final shouldEnable = isWakelockActive;
    if (shouldEnable == _lastAppliedWakelock) return;
    _lastAppliedWakelock = shouldEnable;
    try {
      await _wakelockService.setEnabled(shouldEnable);
    } catch (_) {
      if (!isDisposed && _lastAppliedWakelock == shouldEnable) {
        _lastAppliedWakelock = !shouldEnable;
      }
      rethrow;
    }
    if (!isDisposed && isWakelockActive != _lastAppliedWakelock) {
      await _syncWakelock();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (isDisposed) return;
    final nextForeground = state == AppLifecycleState.resumed;
    if (_isForeground != nextForeground) {
      _isForeground = nextForeground;
      safeNotify();
    }
    _syncWakelock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lastAppliedWakelock = false;
    _wakelockService.setEnabled(false);
    super.dispose();
  }
}
