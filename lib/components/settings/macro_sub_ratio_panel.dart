import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// 탄수화물(당류) 또는 지방(포화·트랜스지방) 세부 비율 슬라이더 확장 패널
class MacroSubRatioPanel extends StatelessWidget {
  const MacroSubRatioPanel({
    super.key,
    required this.settings,
    required this.isCarbs,
    required this.onChangeSugarRatio,
    required this.onChangeFatSubRatios,
    required this.onRequestPercentDialog,
  });

  final DietSettings settings;
  final bool isCarbs;
  final ValueChanged<int> onChangeSugarRatio;
  final void Function({int? saturated, int? trans}) onChangeFatSubRatios;
  final Future<void> Function({
    required String title,
    required int initialValue,
    required int maxValue,
    required ValueChanged<int> onSubmit,
  }) onRequestPercentDialog;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: isCarbs
          ? _SubRatioSlider(
              title: '당류 비율 (탄수화물 대비)',
              percent: s.sugarPercentOfCarbs,
              grams: s.targetSugarGrams,
              maxPercent: 100,
              activeColor: AppColors.accentAmber,
              onChanged: onChangeSugarRatio,
              onTapValue: () => onRequestPercentDialog(
                title: '당류 비율 (%)',
                initialValue: s.sugarPercentOfCarbs,
                maxValue: 100,
                onSubmit: onChangeSugarRatio,
              ),
            )
          : Column(
              children: [
                _SubRatioSlider(
                  title: '포화지방 비율 (지방 대비)',
                  percent: s.saturatedPercentOfFat,
                  grams: s.targetSaturatedFatGrams,
                  maxPercent: 100 - s.transPercentOfFat,
                  activeColor: AppColors.accentOrange,
                  onChanged: (v) => onChangeFatSubRatios(saturated: v),
                  onTapValue: () => onRequestPercentDialog(
                    title: '포화지방 비율 (%)',
                    initialValue: s.saturatedPercentOfFat,
                    maxValue: 100 - s.transPercentOfFat,
                    onSubmit: (v) => onChangeFatSubRatios(saturated: v),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _SubRatioSlider(
                  title: '트랜스지방 비율 (지방 대비)',
                  percent: s.transPercentOfFat,
                  grams: s.targetTransFatGrams,
                  maxPercent: 100 - s.saturatedPercentOfFat,
                  activeColor: AppColors.danger,
                  onChanged: (v) => onChangeFatSubRatios(trans: v),
                  onTapValue: () => onRequestPercentDialog(
                    title: '트랜스지방 비율 (%)',
                    initialValue: s.transPercentOfFat,
                    maxValue: 100 - s.saturatedPercentOfFat,
                    onSubmit: (v) => onChangeFatSubRatios(trans: v),
                  ),
                ),
              ],
            ),
    );
  }
}

class _SubRatioSlider extends StatelessWidget {
  const _SubRatioSlider({
    required this.title,
    required this.percent,
    required this.grams,
    required this.maxPercent,
    required this.activeColor,
    required this.onChanged,
    required this.onTapValue,
  });

  final String title;
  final int percent;
  final double grams;
  final int maxPercent;
  final Color activeColor;
  final ValueChanged<int> onChanged;
  final VoidCallback onTapValue;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                style: AppTypography.label,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            GestureDetector(
              onTap: onTapValue,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                ),
                child: Text(
                  '$percent% (${grams.toStringAsFixed(1)}g)',
                  style: AppTypography.caption.copyWith(
                    color: activeColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
        Slider(
          value: percent.toDouble().clamp(0, 100),
          min: 0,
          max: 100,
          divisions: 100,
          activeColor: activeColor,
          inactiveColor: AppColors.surfaceSubtle,
          thumbColor: AppColors.primary,
          onChanged: (v) {
            final next = v.round().clamp(0, maxPercent);
            onChanged(next);
          },
        ),
      ],
    );
  }
}
