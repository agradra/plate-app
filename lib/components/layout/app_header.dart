import 'package:material_ui/material_ui.dart';
import '../../models/app_tab.dart';
import '../../theme/app_spacing.dart';
import '../common/expanding_segmented_bar.dart';
import '../common/icons/bolt_icon.dart';
import '../common/icons/dumbbell_icon.dart';
import '../common/icons/utensils_icon.dart';
import '../common/plate_title_logo.dart';

/// 상단 공통 헤더
/// - 배경색과 하단 보더 없이 투명하게 배치
/// - 좌측: `PlateTitleLogo`
/// - 우측: `ExpandingSegmentedBar` (설정 · 운동 · 식단 탭 전환)
class AppHeader extends StatefulWidget {
  const AppHeader({
    super.key,
    required this.currentTab,
    required this.onSelectTab,
  });

  final AppTab currentTab;
  final ValueChanged<AppTab> onSelectTab;

  @override
  State<AppHeader> createState() => _AppHeaderState();
}

class _AppHeaderState extends State<AppHeader> {
  final BoltIconController _settingsIconController = BoltIconController();
  final DumbbellIconController _workoutIconController =
      DumbbellIconController();
  final UtensilsIconController _dietIconController = UtensilsIconController();

  void _playIconAnimation(AppTab tab) {
    switch (tab) {
      case AppTab.settings:
        _settingsIconController.startAnimation();
      case AppTab.workout:
        _workoutIconController.startAnimation();
      case AppTab.diet:
        _dietIconController.startAnimation();
    }
  }

  @override
  void didUpdateWidget(covariant AppHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentTab == widget.currentTab) return;

    // 탭 전환으로 currentTab이 바뀔 때 해당 탭 아이콘 애니메이션 재생
    _playIconAnimation(widget.currentTab);
  }

  void _handleSelect(AppTab tab) {
    // 이미 선택된 탭을 다시 눌러도 아이콘 애니메이션을 재생할 수 있도록 처리
    if (tab == widget.currentTab) {
      _playIconAnimation(tab);
      return;
    }
    widget.onSelectTab(tab);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: AppSpacing.headerHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 좌측: 플레이트 타이틀 로고 (우측 세그먼트 바 내부 아이콘과 시각적 균형 맞춤)
              const Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: PlateTitleLogo(
                    key: Key('app_header_logo'),
                    height: 24.0,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // 우측: 설정 · 운동 · 식단 세그먼트 바
              ExpandingSegmentedBar<AppTab>(
                selectedValue: widget.currentTab,
                onChanged: _handleSelect,
                items: [
                  SegmentedTabItem<AppTab>(
                    key: const Key('nav_tab_settings'),
                    value: AppTab.settings,
                    label: AppTab.settings.label,
                    iconBuilder: (_, isActive, color) => BoltIcon(
                      size: 18,
                      isActive: isActive,
                      controller: _settingsIconController,
                      color: color,
                    ),
                  ),
                  SegmentedTabItem<AppTab>(
                    key: const Key('nav_tab_workout'),
                    value: AppTab.workout,
                    label: AppTab.workout.label,
                    iconBuilder: (_, isActive, color) => DumbbellIcon(
                      size: 18,
                      isActive: isActive,
                      controller: _workoutIconController,
                      color: color,
                    ),
                  ),
                  SegmentedTabItem<AppTab>(
                    key: const Key('nav_tab_diet'),
                    value: AppTab.diet,
                    label: AppTab.diet.label,
                    iconBuilder: (_, isActive, color) => UtensilsIcon(
                      size: 18,
                      isActive: isActive,
                      controller: _dietIconController,
                      color: color,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
