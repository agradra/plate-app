import 'package:material_ui/material_ui.dart';
import '../../models/diet_settings.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_ui_primitives.dart';

/// 식단 영양소 측정·표시 모드(간단 / 상세) 선택 카드
/// - 간단: 칼로리와 탄수화물·단백질·지방만 측정·표시
/// - 상세: 당류·포화/트랜스지방·나트륨·콜레스테롤까지 모두 측정·표시
class NutrientToggleCard extends StatelessWidget {
  const NutrientToggleCard({
    super.key,
    required this.mode,
    required this.onChangedMode,
    this.embeddedInPopup = false,
  });

  final NutrientDisplayMode mode;
  final ValueChanged<NutrientDisplayMode> onChangedMode;
  final bool embeddedInPopup;

  @override
  Widget build(BuildContext context) {
    final description = mode == NutrientDisplayMode.simple
        ? '칼로리와 탄수화물·단백질·지방만 측정하고 표시합니다'
        : '당류·포화/트랜스지방·나트륨·콜레스테롤까지 모두 측정하고 표시합니다';

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!embeddedInPopup) ...[
          const Text('표시 영양소', style: AppTypography.titleMedium),
          const SizedBox(height: AppSpacing.xs),
        ],
        AnimatedSwitcher(
          duration: AppMotion.normal,
          switchInCurve: AppMotion.standardCurve,
          switchOutCurve: AppMotion.standardCurve,
          child: Align(
            key: ValueKey(mode),
            alignment: Alignment.centerLeft,
            child: Text(description, style: AppTypography.caption),
          ),
        ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _ModeOptionButton(
                  key: const Key('nutrient_mode_simple'),
                  title: '간단',
                  subtitle: '칼로리 · 탄단지',
                  isSelected: mode == NutrientDisplayMode.simple,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(AppSpacing.radiusMd),
                    right: Radius.circular(AppSpacing.bentoInnerRadius),
                  ),
                  onTap: () => onChangedMode(NutrientDisplayMode.simple),
                ),
              ),
              const SizedBox(width: AppSpacing.bentoGap),
              Expanded(
                child: _ModeOptionButton(
                  key: const Key('nutrient_mode_detailed'),
                  title: '상세',
                  subtitle: '전체 영양소',
                  isSelected: mode == NutrientDisplayMode.detailed,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(AppSpacing.bentoInnerRadius),
                    right: Radius.circular(AppSpacing.radiusMd),
                  ),
                  onTap: () => onChangedMode(NutrientDisplayMode.detailed),
                ),
              ),
            ],
          ),
        ],
    );
    if (embeddedInPopup) return content;
    return PlateSectionCard(child: content);
  }
}

class _ModeOptionButton extends StatelessWidget {
  const _ModeOptionButton({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.borderRadius,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool isSelected;
  final BorderRadius borderRadius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.normal,
        curve: AppMotion.standardCurve,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md2,
          vertical: AppSpacing.md2,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surfaceElevated,
          borderRadius: borderRadius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedDefaultTextStyle(
              duration: AppMotion.normal,
              curve: AppMotion.standardCurve,
              style: AppTypography.label.copyWith(
                color:
                    isSelected ? AppColors.textOnAccent : AppColors.textPrimary,
              ),
              child: Text(title),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: AppMotion.normal,
              curve: AppMotion.standardCurve,
              style: AppTypography.caption.copyWith(
                color: isSelected
                    ? AppColors.textOnAccent.withValues(alpha: 0.72)
                    : AppColors.textSecondary,
              ),
              child: Text(subtitle),
            ),
          ],
        ),
      ),
    );
  }
}
