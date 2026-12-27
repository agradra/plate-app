import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../models/meal_nutrition.dart';
import '../../models/nutrient_type.dart';
import '../../state/diet_settings_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_ui_primitives.dart';
import '../common/spring_range_slider.dart';

/// 설정 탭의 영양소별 최소/최대 목표 범위 설정 카드 (g/mg 직접 입력)
class NutrientGoalSettingsCard extends StatelessWidget {
  const NutrientGoalSettingsCard({
    super.key,
    required this.controller,
    this.embeddedInPopup = false,
  });

  final DietSettingsController controller;
  final bool embeddedInPopup;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.settings;
        final macroSum = s.macroCalorieSum;
        final enabled = s.enabledNutrientList;

        final summaryText = Text(
          '탄·단·지 합산 ${NutrientFormatter.formatComma(macroSum.minKcal.round())}~${NutrientFormatter.formatComma(macroSum.maxKcal.round())} kcal / 목표 ${DietSettings.formatRange(s.calorieRange, ' kcal', integerOnly: true)}',
          style: AppTypography.caption.copyWith(
            color: macroSum.maxKcal > s.maxCalories + 1
                ? AppColors.warning
                : AppColors.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (embeddedInPopup)
              summaryText
            else ...[
              const Text('영양소 목표 범위', style: AppTypography.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              summaryText,
            ],
            const SizedBox(height: AppSpacing.md),

            // 각 영양소별 최소/최대 입력 행
            for (var i = 0; i < enabled.length; i++) ...[
              if (i > 0) ...[
                const SizedBox(height: AppSpacing.sm),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: AppSpacing.sm),
              ],
              _NutrientRangeRow(
                key: ValueKey('nutrient_goal_row_${enabled[i].name}'),
                type: enabled[i],
                settings: s,
                controller: controller,
              ),
            ],
          ],
        );
        if (embeddedInPopup) return content;
        return PlateSectionCard(child: content);
      },
    );
  }
}

class _NutrientRangeRow extends StatelessWidget {
  const _NutrientRangeRow({
    super.key,
    required this.type,
    required this.settings,
    required this.controller,
  });

  final NutrientType type;
  final DietSettings settings;
  final DietSettingsController controller;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final committedRange = s.rangeFor(type);
    final accent = AppColors.colorForNutrient(type);
    final unit = type.unit;
    final cap = s.maxAllowedGramsFor(type);
    final capInt = cap.floor();
    final maxFieldLimit = math.max(capInt, committedRange.max.floor());
    final sliderMax = type == NutrientType.sodium
        ? math.max(4000.0, committedRange.max)
        : (type == NutrientType.cholesterol
            ? math.max(600.0, committedRange.max)
            : math.max(1.0, maxFieldLimit.toDouble()));
    final safeSliderEnd = committedRange.max.clamp(0.0, sliderMax);
    final safeSliderStart = committedRange.min.clamp(0.0, safeSliderEnd);
    final canSlide = cap > 0 || committedRange.max > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 라벨 + 현재 범위 요약
        Row(
          children: [
            Text(type.label, style: AppTypography.label),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                DietSettings.formatRange(
                  committedRange,
                  type.unit,
                  integerOnly: true,
                ),
                style: AppTypography.caption.copyWith(
                  color: AppColors.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),

        // 스프링 듀얼 슬라이더 (드래그 중 메모리 즉시 반영, 놓을 때 1회 저장)
        SpringRangeSlider(
          min: 0.0,
          max: sliderMax,
          values: RangeValues(safeSliderStart, safeSliderEnd),
          step: 5.0,
          minGap: 0.0,
          enabled: canSlide,
          editable: canSlide,
          unit: unit,
          maxInputLimit: maxFieldLimit.toDouble(),
          minInputKey: Key('nutrient_min_input_${type.name}'),
          maxInputKey: Key('nutrient_max_input_${type.name}'),
          activeColor: accent,
          valueFormatter: (v, _) => '${v.round()}$unit',
          onChanged: canSlide
              ? (values) {
                  controller.setNutrientRange(
                    type,
                    min: values.start.roundToDouble(),
                    max: values.end.roundToDouble(),
                    persist: false,
                  );
                }
              : null,
          onChangeEnd: canSlide
              ? (values) {
                  controller.setNutrientRange(
                    type,
                    min: values.start.roundToDouble(),
                    max: values.end.roundToDouble(),
                    persist: true,
                  );
                }
              : null,
        ),
      ],
    );
  }
}
