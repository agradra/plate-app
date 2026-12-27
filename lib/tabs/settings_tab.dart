import 'package:material_ui/material_ui.dart';

import '../components/common/icons/lucide_icon.dart';
import '../components/common/plate_popup.dart';
import '../components/common/plate_toast.dart';
import '../components/common/plate_ui_primitives.dart';
import '../components/settings/app_info_card.dart';
import '../components/settings/data_backup_card.dart';
import '../components/settings/gemini_settings_card.dart';
import '../components/settings/log_card.dart';
import '../components/settings/nutrient_goal_settings_card.dart';
import '../components/settings/nutrient_toggle_card.dart';
import '../components/settings/reset_time_card.dart';
import '../components/settings/target_calories_card.dart';
import '../constants/app_licenses.dart';
import '../models/diet_settings.dart';
import '../state/diet_settings_controller.dart';
import '../state/gemini_settings_controller.dart';
import '../state/popup_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// 설정 탭 (좌측, index 0) - 식단 / 기타 벤토 버튼 그리드에서 각 설정을 팝업으로 오픈
class SettingsTab extends StatefulWidget {
  const SettingsTab({
    super.key,
    this.controller,
    this.geminiSettingsController,
    this.onDataRestored,
  });

  final DietSettingsController? controller;
  final GeminiSettingsController? geminiSettingsController;
  final Future<void> Function()? onDataRestored;

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  late DietSettingsController _controller;
  late bool _ownsController;
  late GeminiSettingsController _geminiSettingsController;
  late bool _ownsGeminiSettingsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? DietSettingsController();
    _ownsGeminiSettingsController = widget.geminiSettingsController == null;
    _geminiSettingsController =
        widget.geminiSettingsController ?? GeminiSettingsController();
  }

  @override
  void didUpdateWidget(covariant SettingsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (_ownsController) _controller.dispose();
      _ownsController = widget.controller == null;
      _controller = widget.controller ?? DietSettingsController();
    }
    if (oldWidget.geminiSettingsController != widget.geminiSettingsController) {
      if (_ownsGeminiSettingsController) _geminiSettingsController.dispose();
      _ownsGeminiSettingsController = widget.geminiSettingsController == null;
      _geminiSettingsController =
          widget.geminiSettingsController ?? GeminiSettingsController();
    }
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    if (_ownsGeminiSettingsController) _geminiSettingsController.dispose();
    super.dispose();
  }

  void _openSettingsPopup({
    required String title,
    double? heightFactor,
    bool fitContent = false,
    Listenable? resetListenable,
    bool Function()? canReset,
    VoidCallback? onReset,
    required WidgetBuilder contentBuilder,
  }) {
    final trailingAction =
        (onReset != null && resetListenable != null && canReset != null)
            ? ListenableBuilder(
                listenable: resetListenable,
                builder: (_, _) => _PopupResetButton(
                  visible: canReset(),
                  onTap: onReset,
                ),
              )
            : null;
    PlatePopupScope.of(context).open(
      PlatePopupRequest(
        heightFactor: heightFactor,
        fitContent: fitContent,
        title: title,
        trailingAction: trailingAction,
        builder: (popupCtx, _) {
          final bottomInset = MediaQuery.viewInsetsOf(popupCtx).bottom;
          final scrollView = ScrollConfiguration(
            behavior: ScrollConfiguration.of(popupCtx).copyWith(
              overscroll: false,
            ),
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                fitContent ? AppSpacing.xs : AppSpacing.sm,
                AppSpacing.md,
                fitContent ? AppSpacing.md : AppSpacing.lg,
              ),
              child: contentBuilder(popupCtx),
            ),
          );
          final body = fitContent
              ? scrollView
              : Stack(
                  children: [
                    scrollView,
                    const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: PlateEdgeFadeMask(
                        color: AppColors.surface,
                        height: 14,
                        fromTop: true,
                      ),
                    ),
                    const Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: PlateEdgeFadeMask(
                        color: AppColors.surface,
                        height: 18,
                        fromTop: false,
                      ),
                    ),
                  ],
                );
          return Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: body,
          );
        },
      ),
    );
  }

  Future<void> _confirmResetAllSettings() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        title: const Text('전체 설정 초기화', style: AppTypography.titleMedium),
        content: const Text(
          '식단 목표, 표시 모드, 리셋 시간, AI 설정(API 키 포함)을 모두 기본값으로 되돌립니다.\n저장된 식단 기록과 즐겨찾기는 유지됩니다.',
          style: AppTypography.bodyMuted,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text(
              '취소',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            key: const Key('settings_reset_all_confirm'),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text(
              '초기화',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _controller.resetToDefault();
    await _geminiSettingsController.resetToDefault();
    PlateToast.success('전체 설정을 초기화했습니다');
  }

  String _formatResetTime(int hour, int minute) {
    final period = hour < 12 ? '오전' : '오후';
    final h12 = (hour % 12 == 0 ? 12 : hour % 12).toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$period $h12:$m';
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      children: [
        // 1. 식단 설정 묶음
        const _SettingsSectionHeader(
          icon: LucideIconType.utensils,
          title: '식단',
        ),
        const SizedBox(height: AppSpacing.sm),
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final s = _controller.settings;
            final items = <_SettingsTileData>[
              _SettingsTileData(
                key: const Key('settings_tile_calories'),
                icon: LucideIconType.flame,
                title: '목표 칼로리',
                subtitle: DietSettings.formatRange(
                  s.calorieRange,
                  ' kcal',
                  integerOnly: true,
                ),
                onTap: () => _openSettingsPopup(
                  title: '목표 칼로리',
                  fitContent: true,
                  resetListenable: _controller,
                  canReset: () =>
                      _controller.settings.minCalories !=
                          DietSettings.defaultMinCalories ||
                      _controller.settings.maxCalories !=
                          DietSettings.defaultMaxCalories,
                  onReset: () {
                    _controller.setCalorieRange(
                      min: DietSettings.defaultMinCalories,
                      max: DietSettings.defaultMaxCalories,
                      scaleMacros: true,
                    );
                    PlateToast.show('목표 칼로리를 초기화했습니다');
                  },
                  contentBuilder: (_) => TargetCaloriesCard(
                    controller: _controller,
                    embeddedInPopup: true,
                  ),
                ),
              ),
              _SettingsTileData(
                key: const Key('settings_tile_nutrients'),
                icon: LucideIconType.pieChart,
                title: '영양소 목표',
                subtitle: '범위 · 비율 설정',
                onTap: () => _openSettingsPopup(
                  title: '영양소 목표',
                  heightFactor: 0.92,
                  resetListenable: _controller,
                  canReset: () => _controller.hasCustomNutrientRanges,
                  onReset: () {
                    _controller.resetNutrientRanges();
                    PlateToast.show('영양소 목표를 초기화했습니다');
                  },
                  contentBuilder: (_) => NutrientGoalSettingsCard(
                    controller: _controller,
                    embeddedInPopup: true,
                  ),
                ),
              ),
              _SettingsTileData(
                key: const Key('settings_tile_display_mode'),
                icon: LucideIconType.slidersHorizontal,
                title: '표시 영양소',
                subtitle: s.nutrientDisplayMode == NutrientDisplayMode.simple
                    ? '간단 모드'
                    : '상세 모드',
                onTap: () => _openSettingsPopup(
                  title: '표시 영양소',
                  fitContent: true,
                  resetListenable: _controller,
                  canReset: () =>
                      _controller.settings.nutrientDisplayMode !=
                      NutrientDisplayMode.detailed,
                  onReset: () {
                    _controller.setNutrientDisplayMode(
                      NutrientDisplayMode.detailed,
                    );
                    PlateToast.show('표시 영양소를 초기화했습니다');
                  },
                  contentBuilder: (_) => ListenableBuilder(
                    listenable: _controller,
                    builder: (_, _) => NutrientToggleCard(
                      mode: _controller.settings.nutrientDisplayMode,
                      onChangedMode: _controller.setNutrientDisplayMode,
                      embeddedInPopup: true,
                    ),
                  ),
                ),
              ),
              _SettingsTileData(
                key: const Key('settings_tile_reset_time'),
                icon: LucideIconType.clock,
                title: '하루 리셋 시간',
                subtitle: _formatResetTime(s.resetHour, s.resetMinute),
                onTap: () => _openSettingsPopup(
                  title: '하루 리셋 시간',
                  fitContent: true,
                  resetListenable: _controller,
                  canReset: () =>
                      _controller.settings.resetHour != 4 ||
                      _controller.settings.resetMinute != 0,
                  onReset: () {
                    _controller.setResetTime(
                      hour: 4,
                      minute: 0,
                    );
                    PlateToast.show('하루 리셋 시간을 초기화했습니다');
                  },
                  contentBuilder: (_) => ListenableBuilder(
                    listenable: _controller,
                    builder: (_, _) => ResetTimeCard(
                      resetHour: _controller.settings.resetHour,
                      resetMinute: _controller.settings.resetMinute,
                      embeddedInPopup: true,
                      onChangedTime: (hour, minute) => _controller.setResetTime(
                        hour: hour,
                        minute: minute,
                      ),
                    ),
                  ),
                ),
              ),
            ];
            return _SettingsBentoGrid(items: items);
          },
        ),

        const SizedBox(height: AppSpacing.lg),

        // 2. 기타 설정 묶음
        const _SettingsSectionHeader(
          icon: LucideIconType.layoutGrid,
          title: '기타',
        ),
        const SizedBox(height: AppSpacing.sm),
        ListenableBuilder(
          listenable: _geminiSettingsController,
          builder: (context, _) {
            final items = <_SettingsTileData>[
              _SettingsTileData(
                key: const Key('settings_tile_ai'),
                icon: LucideIconType.sparkles,
                title: 'AI 설정',
                subtitle: _geminiSettingsController.apiKey.trim().isNotEmpty
                    ? _geminiSettingsController.model
                    : '미설정',
                onTap: () => _openSettingsPopup(
                  title: 'AI 설정',
                  fitContent: true,
                  resetListenable: _geminiSettingsController,
                  canReset: () => !_geminiSettingsController.isDefault,
                  onReset: () {
                    _geminiSettingsController.resetToDefault();
                    PlateToast.show('AI 설정을 초기화했습니다');
                  },
                  contentBuilder: (_) => GeminiSettingsCard(
                    controller: _geminiSettingsController,
                    embeddedInPopup: true,
                  ),
                ),
              ),
              _SettingsTileData(
                key: const Key('settings_tile_backup'),
                icon: LucideIconType.database,
                title: '데이터 관리',
                subtitle: '백업 · 복구 · 초기화',
                onTap: () => _openSettingsPopup(
                  title: '데이터 관리',
                  fitContent: true,
                  contentBuilder: (_) => DataBackupCard(
                    getCurrentSettings: () => _controller.settings,
                    onRestoreSettings: _controller.replaceSettings,
                    onResetSettings: (_) => _controller.resetToDefault(),
                    onDataRestored: widget.onDataRestored,
                    embeddedInPopup: true,
                  ),
                ),
              ),
              _SettingsTileData(
                key: const Key('settings_log_card'),
                icon: LucideIconType.scrollText,
                title: '로그',
                subtitle: '세션 실행 기록',
                onTap: () => LogCard.open(context),
              ),
              _SettingsTileData(
                key: const Key('settings_tile_reset_all'),
                icon: LucideIconType.rotateCcw,
                title: '전체 설정 초기화',
                subtitle: '모든 설정 기본값 복원',
                onTap: _confirmResetAllSettings,
              ),
              _SettingsTileData(
                key: const Key('settings_tile_version'),
                icon: LucideIconType.info,
                title: '앱 정보',
                subtitle: 'v${AppInfoMetadata.version} · 라이선스',
                onTap: () => _openSettingsPopup(
                  title: '앱 정보',
                  heightFactor: 0.85,
                  contentBuilder: (_) => const AppInfoCard(),
                ),
              ),
            ];
            return _SettingsBentoGrid(items: items);
          },
        ),
      ],
    );
  }
}

class _PopupResetButton extends StatelessWidget {
  const _PopupResetButton({
    required this.visible,
    required this.onTap,
  });

  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        key: const Key('settings_popup_reset_btn'),
        opacity: visible ? 1.0 : 0.0,
        duration: AppMotion.fast,
        curve: Curves.easeOutCubic,
        child: AnimatedScale(
          scale: visible ? 1.0 : 0.8,
          duration: AppMotion.fast,
          curve: Curves.easeOutCubic,
          child: Semantics(
            button: true,
            enabled: visible,
            label: '초기화',
            child: GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LucideIcon(
                      icon: LucideIconType.rotateCcw,
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '초기화',
                      style: AppTypography.caption.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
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

class _SettingsSectionHeader extends StatelessWidget {
  const _SettingsSectionHeader({
    required this.icon,
    required this.title,
  });

  final LucideIconType icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Row(
        children: [
          LucideIcon(icon: icon, size: 17, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.xs2),
          Text(
            title,
            style: AppTypography.label.copyWith(
              fontSize: 13.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsTileData {
  const _SettingsTileData({
    required this.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final Key key;
  final LucideIconType icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
}

class _SettingsBentoGrid extends StatelessWidget {
  const _SettingsBentoGrid({required this.items});

  final List<_SettingsTileData> items;

  @override
  Widget build(BuildContext context) {
    const columns = 2;
    final rowCount = (items.length + columns - 1) ~/ columns;

    return Column(
      children: [
        for (var row = 0; row < rowCount; row++) ...[
          if (row > 0) const SizedBox(height: AppSpacing.bentoGap),
          Row(
            children: [
              for (var col = 0; col < columns; col++) ...[
                if (col > 0) const SizedBox(width: AppSpacing.bentoGap),
                Expanded(
                  child: _buildCell(row * columns + col),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCell(int index) {
    if (index >= items.length) {
      return const SizedBox.shrink();
    }
    final data = items[index];
    final radius = AppSpacing.bentoGridRadius(
      index: index,
      count: items.length,
    );
    return _SettingsBentoTile(
      key: data.key,
      icon: data.icon,
      title: data.title,
      subtitle: data.subtitle,
      borderRadius: radius,
      onTap: data.onTap,
    );
  }
}

class _SettingsBentoTile extends StatelessWidget {
  const _SettingsBentoTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.borderRadius,
    this.onTap,
  });

  final LucideIconType icon;
  final String title;
  final String subtitle;
  final BorderRadius borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: AppColors.primary.withValues(alpha: 0.08),
        highlightColor: AppColors.primary.withValues(alpha: 0.04),
        child: SizedBox(
          height: 96,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    LucideIcon(
                      icon: icon,
                      size: 18,
                      color: AppColors.textPrimary,
                    ),
                    const Spacer(),
                    if (onTap != null)
                      const LucideIcon(
                        icon: LucideIconType.chevronRight,
                        size: 15,
                        color: AppColors.textMuted,
                      ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label.copyWith(
                        fontSize: 13.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
