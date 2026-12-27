import 'package:material_ui/material_ui.dart';
import '../components/common/keep_alive_tab.dart';
import '../components/common/plate_popup.dart';
import '../components/common/plate_side_popup.dart';
import '../components/layout/app_header.dart';
import '../models/app_tab.dart';
import '../state/diet_log_controller.dart';
import '../state/diet_settings_controller.dart';
import '../state/favorite_meal_controller.dart';
import '../state/gemini_settings_controller.dart';
import '../state/navigation_controller.dart';
import '../state/popup_controller.dart';
import '../state/screen_awake_controller.dart';
import '../tabs/diet_tab.dart';
import '../tabs/settings_tab.dart';
import '../tabs/workout_tab.dart';

/// 상단 헤더와 3개의 독립 탭(설정 / 운동 / 식단) 및 공용 팝업 호스트를 조합하는 메인 셸
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    this.initialTab = AppTab.diet,
  });

  final AppTab initialTab;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  late final NavigationController _navigationController;
  late final ScreenAwakeController _screenAwakeController;
  late final DietSettingsController _dietSettingsController;
  late final DietLogController _dietLogController;
  late final FavoriteMealController _favoriteMealController;
  late final GeminiSettingsController _geminiSettingsController;
  late final PlatePopupController _popupController;
  late final PlateSidePopupController _sidePopupController;
  late final Listenable _popupStateListenable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _navigationController = NavigationController(initialTab: widget.initialTab);
    _screenAwakeController = ScreenAwakeController(
      initialWorkoutTabActive: widget.initialTab == AppTab.workout,
    );
    _navigationController.addListener(_syncWorkoutTabAwake);
    _dietSettingsController = DietSettingsController();
    _dietSettingsController.addListener(_handleSettingsChanged);

    final initialSettings = _dietSettingsController.settings;
    final today = initialSettings.resolveLogicalDate(DateTime.now());
    _dietLogController = DietLogController(
      initialDate: today,
      initialSettings: initialSettings,
    )..loadDate(today, initialSettings);
    _favoriteMealController = FavoriteMealController()..load();

    _geminiSettingsController = GeminiSettingsController();
    _popupController = PlatePopupController();
    _sidePopupController = PlateSidePopupController();
    _popupStateListenable = Listenable.merge([
      _sidePopupController,
      _popupController,
    ]);
  }

  void _syncWorkoutTabAwake() {
    _screenAwakeController.setWorkoutTabActive(
      _navigationController.currentTab == AppTab.workout,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _dietLogController.refreshDateIfNeeded(_dietSettingsController.settings);
    }
  }

  void _handleSettingsChanged() {
    if (_dietSettingsController.isBulkReplacing) return;
    _dietLogController.syncLiveSettings(
      _dietSettingsController.settings,
    );
  }

  Future<void> _handleDataRestored() async {
    final latestSettings = _dietSettingsController.settings;
    await Future.wait([
      _dietLogController.resetAndReload(latestSettings),
      _favoriteMealController.load(),
    ]);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _navigationController.removeListener(_syncWorkoutTabAwake);
    _dietSettingsController.removeListener(_handleSettingsChanged);
    _popupController.dispose();
    _sidePopupController.dispose();
    _navigationController.dispose();
    _screenAwakeController.dispose();
    _dietLogController.dispose();
    _favoriteMealController.dispose();
    _dietSettingsController.dispose();
    _geminiSettingsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PlateSidePopupScope(
      notifier: _sidePopupController,
      child: PlatePopupScope(
        notifier: _popupController,
        child: ListenableBuilder(
          listenable: _popupStateListenable,
          builder: (context, child) {
            final hasAnyPopup =
                _sidePopupController.isOpen || _popupController.isOpen;
            return PopScope(
              canPop: !hasAnyPopup,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) return;
                if (_sidePopupController.isOpen) {
                  _sidePopupController.close();
                } else if (_popupController.isOpen) {
                  _popupController.handleSystemBack();
                }
              },
              child: child!,
            );
          },
          child: PlateSidePopupHost(
            controller: _sidePopupController,
            handleBack: false,
            child: PlatePopupHost(
              controller: _popupController,
              handleBack: false,
              child: Scaffold(
              body: Column(
                children: [
                  ListenableBuilder(
                    listenable: _navigationController,
                    builder: (context, _) {
                      return AppHeader(
                        currentTab: _navigationController.currentTab,
                        onSelectTab: _navigationController.selectTab,
                      );
                    },
                  ),
                  Expanded(
                    child: PageView(
                      controller: _navigationController.pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      onPageChanged: _navigationController.handlePageChanged,
                      children: [
                        // 좌 -> 우 순서: 설정(0) -> 운동(1) -> 식단(2)
                        KeepAliveTab(
                          child: SettingsTab(
                            controller: _dietSettingsController,
                            geminiSettingsController: _geminiSettingsController,
                            onDataRestored: _handleDataRestored,
                          ),
                        ),
                        const KeepAliveTab(child: WorkoutTab()),
                        KeepAliveTab(
                          child: DietTab(
                            settingsController: _dietSettingsController,
                            logController: _dietLogController,
                            favoriteController: _favoriteMealController,
                            geminiSettingsController: _geminiSettingsController,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
