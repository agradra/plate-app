import 'package:material_ui/material_ui.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_ui_primitives.dart';

/// 허용 오차율(기본 5%) 및 경고 오차율(기본 10%) 설정 카드
/// - 범위: 0~50%
/// - 허용 오차율은 절대 경고 오차율을 초과할 수 없음
class ToleranceCard extends StatelessWidget {
  const ToleranceCard({
    super.key,
    required this.tolerancePercent,
    required this.warningPercent,
    required this.onChangedTolerance,
    required this.onChangedWarning,
  });

  final int tolerancePercent;
  final int warningPercent;
  final ValueChanged<int> onChangedTolerance;
  final ValueChanged<int> onChangedWarning;

  @override
  Widget build(BuildContext context) {
    return PlateSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('오차율 기준', style: AppTypography.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '성공 ±$tolerancePercent% · 조심 ±$warningPercent% · 초과 시 실패',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          _ToleranceRow(
            key: const Key('tolerance_row'),
            label: '허용 오차율',
            value: tolerancePercent,
            maxLimit: warningPercent,
            accentColor: AppColors.accent,
            onChanged: onChangedTolerance,
          ),
          const SizedBox(height: AppSpacing.sm),
          _ToleranceRow(
            key: const Key('warning_row'),
            label: '경고 오차율',
            value: warningPercent,
            maxLimit: 50,
            accentColor: AppColors.warning,
            onChanged: onChangedWarning,
          ),
        ],
      ),
    );
  }
}

class _ToleranceRow extends StatelessWidget {
  const _ToleranceRow({
    super.key,
    required this.label,
    required this.value,
    required this.maxLimit,
    required this.accentColor,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int maxLimit;
  final Color accentColor;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      label,
                      style: AppTypography.body,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PlateStepButton(
                  icon: Icons.remove,
                  onTap: value > 0 ? () => onChanged(value - 1) : null,
                ),
                SizedBox(
                  width: 48,
                  child: Text(
                    '$value%',
                    textAlign: TextAlign.center,
                    style: AppTypography.label.copyWith(
                      color: accentColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                PlateStepButton(
                  icon: Icons.add,
                  onTap: value < maxLimit ? () => onChanged(value + 1) : null,
                ),
              ],
            ),
          ],
        ),
        Slider(
          value: value.toDouble().clamp(0, 50),
          min: 0,
          max: 50,
          divisions: 50,
          activeColor: accentColor,
          inactiveColor: AppColors.surfaceSubtle,
          thumbColor: AppColors.primary,
          onChanged: (v) => onChanged(v.round().clamp(0, maxLimit)),
        ),
      ],
    );
  }
}
