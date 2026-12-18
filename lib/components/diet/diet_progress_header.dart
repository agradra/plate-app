import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../models/meal_nutrition.dart';
import '../../models/nutrient_type.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// 식단 탭 상단 목표 진행률 벤토 그리드 헤더
/// - Tier 1: 전체 폭 칼로리 가로 게이지
/// - Tier 2: 탄수화물·단백질·지방 세로 게이지 (+ 하위 영양소 텍스트)
/// - Tier 3: 나트륨·콜레스테롤 등 비칼로리 가로 게이지
/// - 허용 오차율 이내: 기본 / 경고 오차율 이내: warning / 초과: danger
class DietProgressHeader extends StatelessWidget {
  const DietProgressHeader({
    super.key,
    required this.settings,
    required this.totalCalories,
    required this.nutrientTotals,
    required this.scrollOffset,
  });

  final DietSettings settings;
  final double totalCalories;
  final Map<NutrientType, double> nutrientTotals;
  final double scrollOffset;

  static const double _expandedCalorieHeight = 52.0;
  static const double _collapsedCalorieHeight = 42.0;
  static const double minHeight = 56.0;
  static const double fadeMaskHeight = 10.0;

  static double collapseRangeFor(DietSettings settings) =>
      math.max(1.0, maxHeightFor(settings) - minHeight);
  static const Radius _outerR = Radius.circular(AppSpacing.bentoOuterRadius);
  static const Radius _innerR = Radius.circular(AppSpacing.bentoInnerRadius);
  static const double _gap = AppSpacing.bentoGap;

  static List<NutrientType> _enabledMacros(DietSettings settings) {
    return NutrientType.values
        .where((t) => t.hasCalories && settings.isNutrientEnabled(t))
        .toList();
  }

  static List<NutrientType> _childrenOf(
    DietSettings settings,
    NutrientType parent,
  ) {
    return NutrientType.values
        .where((t) => t.parent == parent && settings.isNutrientEnabled(t))
        .toList();
  }

  static List<NutrientType> _footerNutrients(DietSettings settings) {
    return NutrientType.values.where((t) {
      if (t.hasCalories || !settings.isNutrientEnabled(t)) return false;
      final parent = t.parent;
      // 부모가 없는 비칼로리 영양소이거나, 부모 매크로가 꺼져 고아가 된 하위 영양소
      return parent == null || !settings.isNutrientEnabled(parent);
    }).toList();
  }

  /// 활성화된 영양소 티어에 따라 펼쳐진 헤더의 정확한 높이 계산
  static double maxHeightFor(DietSettings settings) {
    double height = 14.0 + 52.0; // 상하 패딩(6+8) + Tier 1(52)
    if (_enabledMacros(settings).isNotEmpty) {
      height += _gap + 104.0;
    }
    if (_footerNutrients(settings).isNotEmpty) {
      height += _gap + 32.0;
    }
    return height;
  }

  Color _statusTextColor(DietGoalStatus status, Color normalColor) {
    switch (status) {
      case DietGoalStatus.success:
        return normalColor;
      case DietGoalStatus.warning:
        return AppColors.warning;
      case DietGoalStatus.fail:
        return AppColors.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = maxHeightFor(settings);
    final collapseRange = collapseRangeFor(settings);
    final t = (scrollOffset / collapseRange).clamp(0.0, 1.0);
    final easedT = Curves.easeOutCubic.transform(t);
    final currentHeight = lerpDouble(maxHeight, minHeight, t)!;
    final calorieBarHeight =
        lerpDouble(_expandedCalorieHeight, _collapsedCalorieHeight, t)!;
    final calorieClipTop = calorieBarHeight * 0.5;
    final lowerHeight =
        math.max(0.0, maxHeight - (14.0 + _expandedCalorieHeight));
    final detailOpacity = (1.0 - t * 1.25).clamp(0.0, 1.0);
    final detailScale = lerpDouble(1.0, 0.90, easedT)!;
    final lowerTranslateY = calorieClipTop - lowerHeight * t;
    final shadowFactor = Curves.easeOut.transform((t * 2.5).clamp(0.0, 1.0));
    final calorieFontSize = lerpDouble(22.0, 19.0, t)!;
    final percentFontSize = lerpDouble(14.0, 13.0, t)!;

    final safeCalories = math.max(0.0, totalCalories);
    final targetCal = settings.targetCalories.toDouble();
    final calRawRatio = targetCal > 0
        ? (safeCalories / targetCal)
        : (safeCalories > 0 ? 1.0 : 0.0);
    final calRatio = calRawRatio.clamp(0.0, 1.0);
    final calPercent = (calRawRatio * 100).round();
    final calStatus = settings.evaluateUpperStatus(safeCalories, targetCal);

    final macros = _enabledMacros(settings);
    final footerItems = _footerNutrients(settings);
    final hasLowerTiers = macros.isNotEmpty || footerItems.isNotEmpty;

    final tier1BottomR = hasLowerTiers
        ? Radius.circular(
            lerpDouble(
              AppSpacing.bentoInnerRadius,
              AppSpacing.bentoOuterRadius,
              t,
            )!,
          )
        : _outerR;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              key: const Key('diet_progress_header'),
              height: currentHeight,
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs2,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              decoration: const BoxDecoration(color: AppColors.background),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  // 뒤쪽 레이어 (Tiers 2 & 3): 작아지면서 칼로리 바 뒤로 미끄러져 투명해짐
                  if (detailOpacity > 0.01 && hasLowerTiers)
                    Positioned.fill(
                      top: calorieClipTop,
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topCenter,
                          minHeight: 0,
                          maxHeight: maxHeight,
                          child: Transform.translate(
                            offset: Offset(0, lowerTranslateY),
                            child: Transform.scale(
                              scale: detailScale,
                              alignment: Alignment.topCenter,
                              child: Opacity(
                                key: const Key('diet_progress_lower_tiers'),
                                opacity: detailOpacity,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (macros.isNotEmpty) ...[
                                      const SizedBox(height: _gap),
                                      SizedBox(
                                        height: 104.0,
                                        child: _buildMacroRow(
                                          macros: macros,
                                          isBottomRow: footerItems.isEmpty,
                                        ),
                                      ),
                                    ],
                                    if (footerItems.isNotEmpty) ...[
                                      const SizedBox(height: _gap),
                                      SizedBox(
                                        height: 32.0,
                                        child: _buildFooterRow(footerItems),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // 앞쪽 레이어 (Tier 1): 전체 폭 칼로리 가로 게이지
                  Positioned(
                    key: const Key('diet_progress_calorie_bar'),
                    top: 0,
                    left: 0,
                    right: 0,
                    height: calorieBarHeight,
                    child: _DietGaugeCell(
                      ratio: calRatio,
                      direction: Axis.horizontal,
                      status: calStatus,
                      borderRadius: BorderRadius.only(
                        topLeft: _outerR,
                        topRight: _outerR,
                        bottomLeft: tier1BottomR,
                        bottomRight: tier1BottomR,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      NutrientFormatter.formatComma(
                                        safeCalories.round(),
                                      ),
                                      style: AppTypography.metricLarge.copyWith(
                                        fontSize: calorieFontSize,
                                        height: 1.05,
                                        color: _statusTextColor(
                                          calStatus,
                                          AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '/ ${NutrientFormatter.formatComma(settings.targetCalories)} kcal',
                                      style: AppTypography.bodyMuted.copyWith(
                                        fontSize: 12,
                                        color: calStatus ==
                                                DietGoalStatus.success
                                            ? AppColors.textSecondary
                                            : _statusTextColor(
                                                calStatus,
                                                AppColors.textSecondary,
                                              ).withValues(alpha: 0.85),
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              '$calPercent%',
                              style: AppTypography.label.copyWith(
                                fontSize: percentFontSize,
                                fontWeight: FontWeight.w700,
                                color: _statusTextColor(
                                  calStatus,
                                  AppColors.textPrimary,
                                ),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // 간소화 시에만 칼로리 바 아래에 나타나는 그림자 (일반 화면에선 미렌더링)
            if (shadowFactor > 0.01)
              Positioned(
                key: const Key('diet_progress_calorie_shadow'),
                top: AppSpacing.xs2 + calorieBarHeight - 2.0,
                left: AppSpacing.md,
                right: AppSpacing.md,
                height: 12.0,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.scrim.withValues(
                            alpha: 0.48 * shadowFactor,
                          ),
                          AppColors.scrim.withValues(
                            alpha: 0.16 * shadowFactor,
                          ),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        // 스크롤되는 식단 카드가 헤더 뒤로 부드럽게 스며들도록 페이드 마스크
        IgnorePointer(
          child: Container(
            height: fadeMaskHeight,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.background.withValues(alpha: 0.85),
                  AppColors.background.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMacroRow({
    required List<NutrientType> macros,
    required bool isBottomRow,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < macros.length; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(
            child: _buildMacroCell(
              type: macros[i],
              subTypes: _childrenOf(settings, macros[i]),
              borderRadius: BorderRadius.only(
                topLeft: _innerR,
                topRight: _innerR,
                bottomLeft: isBottomRow && i == 0 ? _outerR : _innerR,
                bottomRight:
                    isBottomRow && i == macros.length - 1 ? _outerR : _innerR,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMacroCell({
    required NutrientType type,
    required List<NutrientType> subTypes,
    required BorderRadius borderRadius,
  }) {
    final actual = math.max(0.0, nutrientTotals[type] ?? 0.0);
    final target = settings.targetFor(type);
    final rawRatio =
        target > 0 ? (actual / target) : (actual > 0 ? 1.0 : 0.0);
    final ratio = rawRatio.clamp(0.0, 1.0);
    final status = settings.evaluateUpperStatus(actual, target);

    return _DietGaugeCell(
      ratio: ratio,
      direction: Axis.vertical,
      status: status,
      borderRadius: borderRadius,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      type.label,
                      style: AppTypography.label.copyWith(
                        fontSize: 12,
                        color: _statusTextColor(status, AppColors.textSecondary),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  '${(rawRatio * 100).round()}%',
                  style: AppTypography.caption.copyWith(
                    fontSize: 10,
                    color: _statusTextColor(status, AppColors.textMuted),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: NutrientFormatter.formatNumber(actual),
                      style: AppTypography.label.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _statusTextColor(status, AppColors.textPrimary),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    TextSpan(
                      text:
                          '/${NutrientFormatter.formatNumber(target)}${type.unit}',
                      style: AppTypography.caption.copyWith(
                        fontSize: 10.5,
                        color: status == DietGoalStatus.success
                            ? AppColors.textMuted
                            : _statusTextColor(status, AppColors.textMuted)
                                .withValues(alpha: 0.8),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            for (int i = 0; i < subTypes.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.xxs),
              _buildSubLine(subTypes[i]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSubLine(NutrientType sub) {
    final actual = nutrientTotals[sub] ?? 0.0;
    final target = settings.targetFor(sub);
    final status = settings.evaluateUpperStatus(actual, target);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              sub.label,
              style: AppTypography.caption.copyWith(
                fontSize: 10,
                color: _statusTextColor(status, AppColors.textMuted),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              '${NutrientFormatter.formatNumber(actual)}/${NutrientFormatter.formatNumber(target)}${sub.unit}',
              style: AppTypography.caption.copyWith(
                fontSize: 10,
                color: _statusTextColor(status, AppColors.textSecondary),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFooterRow(List<NutrientType> items) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(
            child: _buildFooterCell(
              items[i],
              borderRadius: BorderRadius.only(
                topLeft: _innerR,
                topRight: _innerR,
                bottomLeft: i == 0 ? _outerR : _innerR,
                bottomRight: i == items.length - 1 ? _outerR : _innerR,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFooterCell(
    NutrientType type, {
    required BorderRadius borderRadius,
  }) {
    final actual = nutrientTotals[type] ?? 0.0;
    final target = settings.targetFor(type);
    final ratio = target > 0 ? (actual / target).clamp(0.0, 1.0) : 0.0;
    final status = settings.evaluateUpperStatus(actual, target);

    return _DietGaugeCell(
      ratio: ratio,
      direction: Axis.horizontal,
      status: status,
      borderRadius: borderRadius,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  type.label,
                  style: AppTypography.caption.copyWith(
                    color: _statusTextColor(status, AppColors.textMuted),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs2),
            Flexible(
              flex: 2,
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${NutrientFormatter.formatNumber(actual)}/${NutrientFormatter.formatNumber(target)}${type.unit}',
                    style: AppTypography.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      color: _statusTextColor(status, AppColors.textPrimary),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DietGaugeCell extends StatelessWidget {
  const _DietGaugeCell({
    required this.ratio,
    required this.direction,
    required this.status,
    required this.borderRadius,
    required this.child,
  });

  final double ratio;
  final Axis direction;
  final DietGoalStatus status;
  final BorderRadius borderRadius;
  final Widget child;

  Color get _fillColor {
    switch (status) {
      case DietGoalStatus.success:
        return AppColors.gaugeFill;
      case DietGoalStatus.warning:
        return AppColors.warningSoft;
      case DietGoalStatus.fail:
        return AppColors.dangerSoft;
    }
  }

  Color get _edgeColor {
    switch (status) {
      case DietGoalStatus.success:
        return AppColors.gaugeEdge;
      case DietGoalStatus.warning:
        return AppColors.warningGaugeEdge;
      case DietGoalStatus.fail:
        return AppColors.dangerGaugeEdge;
    }
  }

  @override
  Widget build(BuildContext context) {
    final clamped = ratio.clamp(0.0, 1.0);
    final showEdge = clamped > 0.0 && clamped < 1.0;

    return ClipRRect(
      borderRadius: borderRadius,
      child: Container(
        color: AppColors.surfaceElevated,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: Align(
                alignment: direction == Axis.horizontal
                    ? Alignment.centerLeft
                    : Alignment.bottomCenter,
                child: AnimatedFractionallySizedBox(
                  duration: AppMotion.normal,
                  curve: AppMotion.standardCurve,
                  widthFactor: direction == Axis.horizontal ? clamped : 1.0,
                  heightFactor: direction == Axis.vertical ? clamped : 1.0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: _fillColor,
                      border: showEdge
                          ? Border(
                              right: direction == Axis.horizontal
                                  ? BorderSide(color: _edgeColor, width: 1.5)
                                  : BorderSide.none,
                              top: direction == Axis.vertical
                                  ? BorderSide(color: _edgeColor, width: 1.5)
                                  : BorderSide.none,
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}
