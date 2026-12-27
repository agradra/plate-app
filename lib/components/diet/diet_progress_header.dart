import 'dart:math' as math;
import 'dart:typed_data' show Float64List;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../models/nutrient_type.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/sliding_number.dart';

/// 식단 탭 상단 목표 진행률 헤더
/// - 하나의 통합 그라디언트 카드(칼로리 상태에 따라 배경 톤 변화) 안에 모든 영양소 바를 가로로 배치
/// - 각 바는 인셋(inset) 선명한 pill 채움 + 바깥 큰 radius / 안쪽 작은 radius 결합
/// - 하위 영양소(당류 / 포화·트랜스지방)는 상위 바 바로 아래 얇게 밀착 배치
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

  static const double _outerTopPad = AppSpacing.xs2; // 6.0
  static const double _outerBottomPad = AppSpacing.sm; // 8.0
  static const double _cardPadH = 14.0;
  static const double _nutrientCardPadV = 12.0;

  static const double _expandedCalorieBarH = 56.0;
  static const double _collapsedCalorieBarH = 44.0;
  static const double _calorieToNutrientGap = AppSpacing.bentoGap; // 6.0

  static const double _macroLabelH = 16.0;
  static const double _macroBarGap = 4.0;
  static const double _macroBarH = 10.5;
  static const double _subAttachGap = 3.0;
  static const double _subBarH = 4.5;
  static const double _subLabelGap = 2.0;
  static const double _subLabelH = 14.0;
  static const double _macroSpacing = 13.0;
  static const double _footerTopGap = 14.0;
  static const double _footerLabelH = 15.0;
  static const double _footerBarGap = 5.0;
  static const double _footerBarH = 6.5;
  static const double _footerRowH =
      _footerLabelH + _footerBarGap + _footerBarH; // 26.5

  static const double _collapsedNutrientPadV = 9.0;
  static const double _collapsedMacroBarH = 6.0;
  static const double _collapsedMacroGap = 6.0;
  static const double _collapsedNutrientCardH =
      _collapsedNutrientPadV * 2 + _collapsedMacroBarH; // 24.0

  static const double minHeight =
      _outerTopPad + _outerBottomPad + _collapsedCalorieBarH; // 58.0
  static const double fadeMaskHeight = 10.0;

  static double minHeightFor(DietSettings settings) {
    if (_enabledMacros(settings).isNotEmpty) {
      return _outerTopPad +
          _outerBottomPad +
          _collapsedCalorieBarH +
          _calorieToNutrientGap +
          _collapsedNutrientCardH; // 88.0
    }
    return minHeight;
  }

  static double collapseRangeFor(DietSettings settings) =>
      math.max(1.0, maxHeightFor(settings) - minHeightFor(settings));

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
      return parent == null || !settings.isNutrientEnabled(parent);
    }).toList();
  }

  static double _macroBlockHeight(DietSettings settings, NutrientType macro) {
    final hasSubs = _childrenOf(settings, macro).isNotEmpty;
    return _macroLabelH +
        _macroBarGap +
        _macroBarH +
        (hasSubs ? _subAttachGap + _subBarH + _subLabelGap + _subLabelH : 0.0);
  }

  static double _maxHeightFromGroups(
    DietSettings settings,
    List<NutrientType> macros,
    List<NutrientType> footerItems,
  ) {
    double total = _outerTopPad + _outerBottomPad + _expandedCalorieBarH;
    final hasLower = macros.isNotEmpty || footerItems.isNotEmpty;
    if (!hasLower) return total;

    double nutrientInnerHeight = 0.0;
    for (var i = 0; i < macros.length; i++) {
      if (i > 0) nutrientInnerHeight += _macroSpacing;
      nutrientInnerHeight += _macroBlockHeight(settings, macros[i]);
    }
    if (footerItems.isNotEmpty) {
      if (macros.isNotEmpty) nutrientInnerHeight += _footerTopGap;
      nutrientInnerHeight += _footerRowH;
    }

    return total +
        _calorieToNutrientGap +
        _nutrientCardPadV * 2 +
        nutrientInnerHeight;
  }

  /// 활성화된 영양소에 따라 펼쳐진 헤더의 정확한 높이 계산
  static double maxHeightFor(DietSettings settings) {
    final macros = _enabledMacros(settings);
    final footerItems = _footerNutrients(settings);
    return _maxHeightFromGroups(settings, macros, footerItems);
  }

  static int _decimalPlacesFor(double value) =>
      (value - value.roundToDouble()).abs() < 0.05 ? 0 : 1;

  Color _statusTextColor(DietGoalStatus status, Color normalColor) {
    switch (status) {
      case DietGoalStatus.under:
      case DietGoalStatus.inRange:
        return normalColor;
      case DietGoalStatus.over:
        return AppColors.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    final macros = _enabledMacros(settings);
    final footerItems = _footerNutrients(settings);
    final maxHeight = _maxHeightFromGroups(settings, macros, footerItems);
    final minH = macros.isNotEmpty
        ? (_outerTopPad +
            _outerBottomPad +
            _collapsedCalorieBarH +
            _calorieToNutrientGap +
            _collapsedNutrientCardH)
        : minHeight;
    final collapseRange = math.max(1.0, maxHeight - minH);
    final t = (scrollOffset / collapseRange).clamp(0.0, 1.0);
    final calorieBarH =
        lerpDouble(_expandedCalorieBarH, _collapsedCalorieBarH, t)!;
    final calorieFontSize = lerpDouble(22.0, 18.0, t)!;
    final percentFontSize = lerpDouble(15.0, 13.5, t)!;

    final hasFooter = footerItems.isNotEmpty;
    final hasMacros = macros.isNotEmpty;
    final hasLowerTiers = hasMacros || hasFooter;

    // 겹침 없는 동기화 간소화 안무:
    // 1) 상세 모드: 나트륨·콜레스테롤 슬롯이 지방 아래 경계에서 먼저 접히며 페이드
    // 2) 탄·단·지 글자 & 하위 바(당류·포화·트랜스지방)가 각자의 바에 붙어 함께 올라가며 접힘
    // 3) 탄·단·지 바는 먼저 가로 3등분(horizT)으로 비킨 뒤 같은 줄(vertT)로 정렬되어 겹침 제거
    final footerFullH =
        hasFooter ? ((hasMacros ? _footerTopGap : 0.0) + _footerRowH) : 0.0;
    final footerShare = hasFooter
        ? (hasMacros ? (footerFullH / collapseRange).clamp(0.15, 0.32) : 1.0)
        : 0.0;
    final footerLinear =
        footerShare > 0 ? (t / footerShare).clamp(0.0, 1.0) : 1.0;
    final footerT = Curves.easeInOutCubic.transform(footerLinear);
    final footerOpacity = hasFooter
        ? (1.0 - Curves.easeOut.transform((footerLinear / 0.36).clamp(0.0, 1.0)))
            .clamp(0.0, 1.0)
        : 0.0;
    final footerSlotH = hasFooter ? footerFullH * (1.0 - footerT) : 0.0;

    final macroT = footerShare < 1.0
        ? ((t - footerShare) / (1.0 - footerShare)).clamp(0.0, 1.0)
        : 1.0;
    final detailsOpacity =
        (1.0 - Curves.easeOut.transform((macroT / 0.24).clamp(0.0, 1.0)))
            .clamp(0.0, 1.0);
    final detailsT = Curves.easeInOutCubic
        .transform(((macroT - 0.14) / 0.44).clamp(0.0, 1.0));
    final horizT =
        Curves.easeOutCubic.transform(((macroT - 0.32) / 0.58).clamp(0.0, 1.0));
    final vertT = Curves.easeInOutCubic
        .transform(((macroT - 0.48) / 0.52).clamp(0.0, 1.0));
    final barHeightT = Curves.easeInOutCubic
        .transform(((macroT - 0.25) / 0.75).clamp(0.0, 1.0));
    final shadowFactor = Curves.easeOut.transform((t * 2.5).clamp(0.0, 1.0));

    final safeCalories =
        totalCalories.isFinite ? math.max(0.0, totalCalories) : 0.0;
    final calRange = settings.calorieRange;
    final calRawRatio = calRange.max > 0
        ? (safeCalories / calRange.max)
        : (safeCalories > 0 ? 1.0 : 0.0);
    final calPercent = (calRawRatio * 100).round();
    final calStatus = settings.evaluateRange(safeCalories, calRange);
    final calTrackPos = TargetRangeTrack.computePosition(
      actual: safeCalories,
      minTarget: calRange.min,
      maxTarget: calRange.max,
    );
    final calPercentStyle = AppTypography.label.copyWith(
      fontSize: percentFontSize,
      fontWeight: FontWeight.w700,
      color: _statusTextColor(calStatus, AppColors.textPrimary),
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final calorieBottomRadius = hasMacros
        ? AppSpacing.bentoInnerRadius
        : (hasFooter
            ? lerpDouble(
                AppSpacing.bentoInnerRadius,
                AppSpacing.bentoOuterRadius,
                footerT,
              )!
            : AppSpacing.bentoOuterRadius);
    final calorieCardRadius = BorderRadius.vertical(
      top: const Radius.circular(AppSpacing.bentoOuterRadius),
      bottom: Radius.circular(calorieBottomRadius),
    );
    const nutrientCardRadius = BorderRadius.vertical(
      top: Radius.circular(AppSpacing.bentoInnerRadius),
      bottom: Radius.circular(AppSpacing.bentoOuterRadius),
    );

    // 슬롯 높이 및 각 바의 실시간 Y 좌표 정확히 동기화 계산
    final barH = lerpDouble(_macroBarH, _collapsedMacroBarH, barHeightT)!;
    final labelSlotH = lerpDouble(_macroLabelH + _macroBarGap, 0.0, detailsT)!;
    final macroGap = lerpDouble(_macroSpacing, 6.0, detailsT)!;
    final subSlotHeights = <double>[];
    final stackBarTops = <double>[];
    var yCursor = 0.0;
    for (var i = 0; i < macros.length; i++) {
      if (i > 0) yCursor += macroGap;
      final hasSubs = _childrenOf(settings, macros[i]).isNotEmpty;
      final subFullH = hasSubs
          ? (_subAttachGap + _subBarH + _subLabelGap + _subLabelH)
          : 0.0;
      final subSlotH = lerpDouble(subFullH, 0.0, detailsT)!;
      subSlotHeights.add(subSlotH);
      stackBarTops.add(yCursor + labelSlotH);
      yCursor += labelSlotH + barH + subSlotH;
    }
    final stackedMacroH = hasMacros ? yCursor : 0.0;
    final macroAreaH = hasMacros
        ? lerpDouble(stackedMacroH, _collapsedMacroBarH, vertT)!
        : 0.0;
    final liveBarTops = <double>[
      for (final top in stackBarTops) lerpDouble(top, 0.0, vertT)!,
    ];
    final cardPadV = hasMacros
        ? lerpDouble(_nutrientCardPadV, _collapsedNutrientPadV, vertT)!
        : _nutrientCardPadV * (1.0 - footerT);
    final nutrientCardH =
        hasLowerTiers ? (cardPadV * 2 + macroAreaH + footerSlotH) : 0.0;
    final currentHeight = _outerTopPad +
        calorieBarH +
        (hasLowerTiers && nutrientCardH > 0.5
            ? _calorieToNutrientGap + nutrientCardH
            : 0.0) +
        _outerBottomPad;
    final showNutrientCard =
        hasMacros || (hasFooter && footerOpacity > 0.01 && nutrientCardH > 0.5);

    Widget buildCalorieTextRow({
      required bool onFilled,
      required bool includeValueKey,
    }) {
      final isOver = calStatus == DietGoalStatus.over;
      final valueColor = onFilled
          ? (isOver ? AppColors.dangerDark : AppColors.textOnAccent)
          : AppColors.textPrimary;
      final targetColor = onFilled
          ? (isOver
              ? AppColors.dangerDark.withValues(alpha: 0.72)
              : AppColors.textOnAccent.withValues(alpha: 0.65))
          : (isOver
              ? AppColors.textPrimary.withValues(alpha: 0.75)
              : AppColors.textSecondary);
      final rowPercentStyle = calPercentStyle.copyWith(color: valueColor);

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SlidingNumber(
                      key: includeValueKey
                          ? const Key('diet_progress_calorie_value')
                          : null,
                      value: safeCalories.round(),
                      thousandSeparator: ',',
                      style: AppTypography.metricLarge.copyWith(
                        fontSize: calorieFontSize,
                        height: 1.05,
                        color: valueColor,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        '/ ${DietSettings.formatRange(calRange, ' kcal', integerOnly: true)}',
                        style: AppTypography.bodyMuted.copyWith(
                          fontSize: 12,
                          color: targetColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SlidingNumber(
              value: calPercent,
              thousandSeparator: '',
              suffix: '%',
              style: rowPercentStyle,
              suffixStyle: rowPercentStyle,
            ),
          ],
        ),
      );
    }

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
                _outerTopPad,
                AppSpacing.md,
                _outerBottomPad,
              ),
              decoration: const BoxDecoration(color: AppColors.background),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  // 하단 독립 영양소 그래프 카드:
                  // 1단계: 나트륨·콜레스테롤이 지방 뒤로 가려지며 페이드
                  // 2단계: 탄·단·지 글자 및 하위 바 페이드
                  // 3단계: 탄·단·지 바가 얇아지며 3등분 가로 정렬
                  if (showNutrientCard && hasLowerTiers)
                    Positioned(
                      top: calorieBarH + _calorieToNutrientGap,
                      left: 0,
                      right: 0,
                      height: nutrientCardH,
                      child: Opacity(
                        key: const Key('diet_progress_lower_tiers'),
                        opacity: macros.isNotEmpty ? 1.0 : footerOpacity,
                        child: ClipRRect(
                          borderRadius: nutrientCardRadius,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: calTrackPos.pos),
                            duration: AppMotion.normal,
                            curve: AppMotion.standardCurve,
                            builder: (context, animatedCalPos, child) {
                              return CustomPaint(
                                painter: _CalorieAmbientBackgroundPainter(
                                  pos: animatedCalPos,
                                  inTargetZone: calTrackPos.inTargetZone,
                                  status: calStatus,
                                ),
                                child: child,
                              );
                            },
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: _cardPadH,
                                vertical: cardPadV,
                              ),
                              child: LayoutBuilder(
                                builder: (context, innerConstraints) {
                                  final innerW = innerConstraints.maxWidth;
                                  final macroCount = macros.length;
                                  final collapsedBarW = macroCount > 0
                                      ? (innerW -
                                              _collapsedMacroGap *
                                                  (macroCount - 1)) /
                                          macroCount
                                      : 0.0;

                                  return Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      // 1층(맨 뒤): 나트륨·콜레스테롤 (macroAreaH 아래에서만 클립되어 지방과 겹침 없음)
                                      if (hasFooter &&
                                          footerOpacity > 0.01 &&
                                          footerSlotH > 0.5)
                                        Positioned(
                                          key: const ValueKey(
                                            'diet_progress_footer_pos',
                                          ),
                                          top: macroAreaH,
                                          left: 0,
                                          right: 0,
                                          height: footerSlotH,
                                          child: ClipRect(
                                            child: Stack(
                                              clipBehavior: Clip.hardEdge,
                                              children: [
                                                Positioned(
                                                  top: footerSlotH -
                                                      _footerRowH,
                                                  left: 0,
                                                  right: 0,
                                                  height: _footerRowH,
                                                  child: Opacity(
                                                    key: const Key(
                                                      'diet_progress_footer_row',
                                                    ),
                                                    opacity: footerOpacity,
                                                    child: _buildFooterRow(
                                                      footerItems,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),

                                      // 2층: 탄·단·지 라벨 및 하위 바 (각 바의 실시간 barTop에 묶여 함께 이동하며 접힘)
                                      if (detailsOpacity > 0.01)
                                        for (var i = 0; i < macroCount; i++) ...[
                                          if (labelSlotH > 0.5)
                                            Positioned(
                                              key: ValueKey(
                                                'diet_progress_macro_label_${macros[i].name}',
                                              ),
                                              top: liveBarTops[i] - labelSlotH,
                                              left: 0,
                                              right: 0,
                                              height: labelSlotH,
                                              child: ClipRect(
                                                child: OverflowBox(
                                                  alignment:
                                                      Alignment.bottomCenter,
                                                  minHeight: _macroLabelH +
                                                      _macroBarGap,
                                                  maxHeight: _macroLabelH +
                                                      _macroBarGap,
                                                  child: Opacity(
                                                    opacity: detailsOpacity,
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                        bottom: _macroBarGap,
                                                      ),
                                                      child:
                                                          _buildMacroLabelRow(
                                                        macros[i],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          if (subSlotHeights[i] > 0.5)
                                            Positioned(
                                              key: ValueKey(
                                                'diet_progress_macro_sub_${macros[i].name}',
                                              ),
                                              top: liveBarTops[i] + barH,
                                              left: 0,
                                              right: 0,
                                              height: subSlotHeights[i],
                                              child: ClipRect(
                                                child: OverflowBox(
                                                  alignment:
                                                      Alignment.topCenter,
                                                  minHeight: _subAttachGap +
                                                      _subBarH +
                                                      _subLabelGap +
                                                      _subLabelH,
                                                  maxHeight: _subAttachGap +
                                                      _subBarH +
                                                      _subLabelGap +
                                                      _subLabelH,
                                                  child: Opacity(
                                                    opacity: detailsOpacity,
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                        top: _subAttachGap,
                                                      ),
                                                      child:
                                                          _buildMacroSubsSection(
                                                        macros[i],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],

                                      // 3층(맨 앞): 탄·단·지 메인 바 (가로 3등분 이동 후 세로 합쳐짐 -> 바 겹침 없음)
                                      for (var i = 0; i < macroCount; i++)
                                        Builder(
                                          key: ValueKey(
                                            'diet_progress_macro_bar_pos_${macros[i].name}',
                                          ),
                                          builder: (_) {
                                            final type = macros[i];
                                            final actual = math.max(
                                              0.0,
                                              nutrientTotals[type] ?? 0.0,
                                            );
                                            final range =
                                                settings.rangeFor(type);
                                            final status = settings
                                                .evaluateRange(actual, range);
                                            final accent =
                                                AppColors.colorForNutrient(
                                              type,
                                            );
                                            final subTypes =
                                                _childrenOf(settings, type);
                                            final barLeft = lerpDouble(
                                              0.0,
                                              i *
                                                  (collapsedBarW +
                                                      _collapsedMacroGap),
                                              horizT,
                                            )!;
                                            final barW = lerpDouble(
                                              innerW,
                                              collapsedBarW,
                                              horizT,
                                            )!;
                                            return Positioned(
                                              left: barLeft,
                                              top: liveBarTops[i],
                                              width: barW,
                                              height: barH,
                                              child: InsetSegmentedBar(
                                                key: Key(
                                                  'diet_progress_track_${type.name}',
                                                ),
                                                actual: actual,
                                                range: range,
                                                accentColor: accent,
                                                status: status,
                                                height: barH,
                                                attachBottom:
                                                    subTypes.isNotEmpty &&
                                                        detailsOpacity > 0.35,
                                              ),
                                            );
                                          },
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // 상단 독립 칼로리 바 (대형 카드형 바 내부에 텍스트 배치 + 채움 영역 검정 반전 클립)
                  Positioned(
                    key: const Key('diet_progress_calorie_bar'),
                    top: 0,
                    left: 0,
                    right: 0,
                    height: calorieBarH,
                    child: ClipRRect(
                      borderRadius: calorieCardRadius,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: safeCalories),
                        duration: AppMotion.normal,
                        curve: AppMotion.standardCurve,
                        builder: (context, animatedCalories, _) {
                          return Stack(
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  key: const Key(
                                    'diet_progress_calorie_track',
                                  ),
                                  painter: _InsetSegmentedBarPainter(
                                    actual: animatedCalories,
                                    range: calRange,
                                    accentColor: AppColors.primary,
                                    status: calStatus,
                                    attachTop: false,
                                    attachBottom: false,
                                    isCardBar: true,
                                    bottomOuterRadius: calorieBottomRadius,
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: buildCalorieTextRow(
                                  onFilled: false,
                                  includeValueKey: true,
                                ),
                              ),
                              if (animatedCalories > 0.0 && calRange.max > 0.0)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: ExcludeSemantics(
                                      child: ClipPath(
                                        clipper: _LightFillPathClipper(
                                          actual: animatedCalories,
                                          range: calRange,
                                          bottomOuterRadius:
                                              calorieBottomRadius,
                                        ),
                                        child: buildCalorieTextRow(
                                          onFilled: true,
                                          includeValueKey: false,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // 간소화 시 헤더 영역 바로 아래에 나타나는 그림자
            if (shadowFactor > 0.01)
              Positioned(
                key: const Key('diet_progress_calorie_shadow'),
                top: currentHeight - _outerBottomPad,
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

  Widget _buildMacroLabelRow(NutrientType type) {
    final actual = math.max(0.0, nutrientTotals[type] ?? 0.0);
    final range = settings.rangeFor(type);
    final rawRatio =
        range.max > 0 ? (actual / range.max) : (actual > 0 ? 1.0 : 0.0);
    final status = settings.evaluateRange(actual, range);
    final valueStyle = AppTypography.caption.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: _statusTextColor(status, AppColors.textPrimary),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final targetStyle = AppTypography.caption.copyWith(
      fontSize: 10.5,
      color: status == DietGoalStatus.over
          ? AppColors.danger.withValues(alpha: 0.85)
          : AppColors.textSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final percentStyle = AppTypography.caption.copyWith(
      fontSize: 10.5,
      color: _statusTextColor(status, AppColors.textMuted),
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          type.label,
          style: AppTypography.label.copyWith(
            fontSize: 12,
            color: _statusTextColor(status, AppColors.textPrimary),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SlidingNumber(
                    value: actual,
                    decimalPlaces: _decimalPlacesFor(actual),
                    thousandSeparator: '',
                    style: valueStyle,
                  ),
                  Text(
                    '/${DietSettings.formatRange(range, type.unit)}',
                    style: targetStyle,
                  ),
                  const SizedBox(width: 6),
                  SlidingNumber(
                    value: (rawRatio * 100).round(),
                    thousandSeparator: '',
                    suffix: '%',
                    style: percentStyle,
                    suffixStyle: percentStyle,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMacroSubsSection(NutrientType type) {
    final subTypes = _childrenOf(settings, type);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i < subTypes.length; i++) ...[
              if (i > 0) const SizedBox(width: 6.0),
              Expanded(
                child: Builder(
                  builder: (_) {
                    final subType = subTypes[i];
                    final subActual =
                        math.max(0.0, nutrientTotals[subType] ?? 0.0);
                    final subRange = settings.rangeFor(subType);
                    return InsetSegmentedBar(
                      key: Key('diet_progress_track_${subType.name}'),
                      actual: subActual,
                      range: subRange,
                      accentColor: AppColors.colorForNutrient(subType),
                      status: settings.evaluateRange(subActual, subRange),
                      height: _subBarH,
                      attachTop: true,
                    );
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: _subLabelGap),
        SizedBox(
          height: _subLabelH,
          child: Row(
            children: [
              for (var i = 0; i < subTypes.length; i++) ...[
                if (i > 0) const SizedBox(width: 6.0),
                Expanded(child: _buildSubLine(subTypes[i])),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSubLine(NutrientType sub) {
    final actual = math.max(0.0, nutrientTotals[sub] ?? 0.0);
    final range = settings.rangeFor(sub);
    final status = settings.evaluateRange(actual, range);
    final subValueStyle = AppTypography.caption.copyWith(
      fontSize: 10,
      color: _statusTextColor(status, AppColors.textSecondary),
      fontFeatures: const [FontFeature.tabularFigures()],
    );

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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SlidingNumber(
                  value: actual,
                  decimalPlaces: _decimalPlacesFor(actual),
                  thousandSeparator: '',
                  style: subValueStyle,
                ),
                Text(
                  '/${DietSettings.formatRange(range, sub.unit)}',
                  style: subValueStyle,
                ),
              ],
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
          if (i > 0) const SizedBox(width: 12.0),
          Expanded(child: _buildFooterItem(items[i])),
        ],
      ],
    );
  }

  Widget _buildFooterItem(NutrientType type) {
    final actual = math.max(0.0, nutrientTotals[type] ?? 0.0);
    final range = settings.rangeFor(type);
    final status = settings.evaluateRange(actual, range);
    final accent = AppColors.colorForNutrient(type);
    final footerValueStyle = AppTypography.caption.copyWith(
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
      color: _statusTextColor(status, AppColors.textPrimary),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final footerTargetStyle = AppTypography.caption.copyWith(
      fontSize: 10.5,
      color: status == DietGoalStatus.over
          ? AppColors.danger.withValues(alpha: 0.85)
          : AppColors.textSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _footerLabelH,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                type.label,
                style: AppTypography.caption.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: _statusTextColor(
                    status,
                    AppColors.textPrimary.withValues(alpha: 0.82),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SlidingNumber(
                          value: actual,
                          decimalPlaces: _decimalPlacesFor(actual),
                          thousandSeparator: '',
                          style: footerValueStyle,
                        ),
                        Text(
                          '/${DietSettings.formatRange(range, type.unit)}',
                          style: footerTargetStyle,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        InsetSegmentedBar(
          key: Key('diet_progress_track_${type.name}'),
          actual: actual,
          range: range,
          accentColor: accent,
          status: status,
          height: _footerBarH,
        ),
      ],
    );
  }
}

/// 실제 값 비례 동적 세그먼트 종류
enum TargetRangeSegmentKind {
  under,
  target,
  safe,
  over,
}

typedef TargetRangeSegment = ({
  TargetRangeSegmentKind kind,
  double weight,
  double fillFrac,
  bool entered,
});

/// 실제 값 비례 목표 범위 세그먼트 레이아웃 및 정규화 위치 계산 유틸리티
abstract final class TargetRangeTrack {
  /// 실제 섭취량과 최소/최대 목표치를 기반으로 비례 세그먼트 레이아웃을 계산
  /// - `maxTarget <= 0`: 예외적으로 단일 빨간색(`over`) 바 표시
  /// - `actual <= maxTarget`: 초과 칸 미표시, `[0..min | min..max]` (상한만은 `[0..max]`)
  /// - `actual > maxTarget`: 초과 칸을 실제 초과 비율로 표시하고 앞쪽 칸 비율을 축소
  static ({
    double pos,
    bool inTargetZone,
    bool isOver,
    List<TargetRangeSegment> segments,
  }) computeLayout({
    required double actual,
    required double minTarget,
    required double maxTarget,
  }) {
    final safeActual = actual.isFinite ? math.max(0.0, actual) : 0.0;
    final safeMax = maxTarget.isFinite ? math.max(0.0, maxTarget) : 0.0;
    final safeMin =
        minTarget.isFinite ? minTarget.clamp(0.0, safeMax) : 0.0;

    if (safeMax <= 0) {
      final isOver = safeActual > 1e-6;
      return (
        pos: isOver ? 1.0 : 0.0,
        inTargetZone: false,
        isOver: isOver,
        segments: [
          (
            kind: TargetRangeSegmentKind.over,
            weight: 1.0,
            fillFrac: isOver ? 1.0 : 0.0,
            entered: isOver,
          ),
        ],
      );
    }

    final isOver = safeActual > safeMax + 1e-6;
    final inTargetZone =
        safeMin > 1e-6 && !isOver && safeActual + 1e-6 >= safeMin;
    final axisMax = isOver ? safeActual : safeMax;
    final pos = (safeActual / axisMax).clamp(0.0, 1.0);

    final segments = <TargetRangeSegment>[];
    if (safeMin <= 1e-6) {
      segments.add((
        kind: TargetRangeSegmentKind.safe,
        weight: safeMax / axisMax,
        fillFrac: (safeActual / safeMax).clamp(0.0, 1.0),
        entered: false,
      ));
    } else if (safeMax - safeMin <= 1e-6) {
      segments.add((
        kind: inTargetZone
            ? TargetRangeSegmentKind.target
            : TargetRangeSegmentKind.under,
        weight: safeMax / axisMax,
        fillFrac: (safeActual / safeMax).clamp(0.0, 1.0),
        entered: inTargetZone,
      ));
    } else {
      final span = safeMax - safeMin;
      segments.add((
        kind: TargetRangeSegmentKind.under,
        weight: safeMin / axisMax,
        fillFrac: (safeActual / safeMin).clamp(0.0, 1.0),
        entered: false,
      ));
      segments.add((
        kind: TargetRangeSegmentKind.target,
        weight: span / axisMax,
        fillFrac: ((safeActual - safeMin) / span).clamp(0.0, 1.0),
        entered: safeActual + 1e-6 >= safeMin,
      ));
    }

    if (isOver) {
      segments.add((
        kind: TargetRangeSegmentKind.over,
        weight: (safeActual - safeMax) / axisMax,
        fillFrac: 1.0,
        entered: true,
      ));
    }

    return (
      pos: pos,
      inTargetZone: inTargetZone,
      isOver: isOver,
      segments: segments,
    );
  }

  /// 실제 섭취량을 정규화 좌표(0.0 ~ 1.0) 및 상태 플래그로 변환
  static ({double pos, bool inTargetZone, bool isOver}) computePosition({
    required double actual,
    required double minTarget,
    required double maxTarget,
  }) {
    final layout = computeLayout(
      actual: actual,
      minTarget: minTarget,
      maxTarget: maxTarget,
    );
    return (
      pos: layout.pos,
      inTargetZone: layout.inTargetZone,
      isOver: layout.isOver,
    );
  }
}

/// 실제 값 비례 동적 세그먼트 바 (미초과 시 초과 칸 숨김, 초과 시 비율에 맞춰 빨간 칸 확장)
class InsetSegmentedBar extends StatelessWidget {
  const InsetSegmentedBar({
    super.key,
    required this.actual,
    required this.range,
    required this.accentColor,
    required this.status,
    required this.height,
    this.attachTop = false,
    this.attachBottom = false,
    this.isCardBar = false,
  });

  final double actual;
  final NutrientRange range;
  final Color accentColor;
  final DietGoalStatus status;
  final double height;
  final bool attachTop;
  final bool attachBottom;
  final bool isCardBar;

  @override
  Widget build(BuildContext context) {
    final safeActual = actual.isFinite ? math.max(0.0, actual) : 0.0;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: safeActual),
      duration: AppMotion.normal,
      curve: AppMotion.standardCurve,
      builder: (context, animatedActual, _) {
        return SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _InsetSegmentedBarPainter(
              actual: animatedActual,
              range: range,
              accentColor: accentColor,
              status: status,
              attachTop: attachTop,
              attachBottom: attachBottom,
              isCardBar: isCardBar,
            ),
          ),
        );
      },
    );
  }
}

class _InsetSegmentedBarPainter extends CustomPainter {
  const _InsetSegmentedBarPainter({
    required this.actual,
    required this.range,
    required this.accentColor,
    required this.status,
    required this.attachTop,
    required this.attachBottom,
    required this.isCardBar,
    this.bottomOuterRadius,
  });

  final double actual;
  final NutrientRange range;
  final Color accentColor;
  final DietGoalStatus status;
  final bool attachTop;
  final bool attachBottom;
  final bool isCardBar;
  final double? bottomOuterRadius;

  static const double _gap = 3.0;

  static List<double> _computeSegmentWidths({
    required double w,
    required double h,
    required List<TargetRangeSegment> segments,
    required bool isCardBar,
  }) {
    final n = segments.length;
    if (n == 0) return const [];
    final totalGap = _gap * (n - 1);
    final usableW = math.max(0.0, w - totalGap);
    final segWidths = <double>[
      for (final seg in segments) usableW * seg.weight,
    ];

    void ensureMinWidthAt(int index, double minWidth) {
      if (n <= 1 || segWidths[index] >= minWidth) return;
      final deficit = minWidth - segWidths[index];
      var otherTotal = 0.0;
      for (var i = 0; i < n; i++) {
        if (i != index) otherTotal += segWidths[i];
      }
      if (otherTotal <= 0) return;
      for (var i = 0; i < n; i++) {
        if (i != index) {
          segWidths[i] =
              math.max(0.0, segWidths[i] - deficit * (segWidths[i] / otherTotal));
        }
      }
      segWidths[index] = minWidth;
    }

    // 미세 초과(예: 201 / 200)에서도 빨간 영역이 보이도록 최소 폭 보장
    if (!isCardBar && n > 1 && segments.last.kind == TargetRangeSegmentKind.over) {
      final minOverW = math.min(usableW * 0.25, math.max(h * 0.65, 4.0));
      ensureMinWidthAt(n - 1, minOverW);
    }

    // 카드형 바에서 끝 세그먼트는 작은 radius(innerR) 기준으로만 최소 폭을 보장하고
    // 바깥 큰 radius(outerR)는 C1 접선 호(_buildSegmentPath)로 처리해 비율을 최대한 유지
    if (isCardBar && n > 1) {
      final minEdgeW = math.min(
        usableW * 0.25,
        AppSpacing.bentoInnerRadius,
      );
      ensureMinWidthAt(0, minEdgeW);
      ensureMinWidthAt(n - 1, minEdgeW);
    }

    return segWidths;
  }

  /// 맞닿는 세그먼트 틈(gap)의 양쪽 모서리가 항상 같은 곡률을 갖도록 계산
  static List<Radius> _computeGapRadii({
    required List<double> segWidths,
    required double maxInnerR,
  }) {
    final n = segWidths.length;
    if (n <= 1) return const [];
    return List<Radius>.generate(n - 1, (g) {
      final leftMax = segWidths[g] / 2;
      final rightMax = segWidths[g + 1] / 2;
      final r = math.min(maxInnerR, math.min(leftMax, rightMax));
      return Radius.circular(math.max(0.0, r));
    });
  }

  /// 한쪽(상단 또는 하단) 코너에 대해 왼쪽 곡률(leftR)과 오른쪽 곡률(rightR)을
  /// C1 연속(내접원 접선)으로 잇는 (r, yCenter, thetaTop)을 계산.
  /// thetaTop은 상단 기준 [-pi, -pi/2] 범위(하단은 부호 반전).
  static ({double r, double yCenter, double thetaTop}) _solveCornerArc({
    required double segW,
    required double fillW,
    required double maxHalfH,
    required double innerR,
    required double leftR,
    required double rightR,
  }) {
    final l = leftR.clamp(0.0, maxHalfH);
    final remaining = math.max(0.0, segW - fillW);
    final double endR;
    if (rightR > innerR) {
      endR = math.max(innerR, rightR - remaining);
    } else if (rightR < innerR && remaining < innerR) {
      final t = (remaining / innerR).clamp(0.0, 1.0);
      endR = rightR + (innerR - rightR) * t;
    } else {
      endR = innerR;
    }
    final targetR = endR.clamp(0.0, maxHalfH);
    if (fillW >= l + targetR) {
      return (r: targetR, yCenter: targetR, thetaTop: -math.pi / 2);
    }
    // fillW < l + targetR: 왼쪽 호(반지름 l)에 내접하고 x = fillW에 접하는 원 계산
    // fillW * 0.32 비율로 유지해 극소 구간에서도 외곽 곡선에 밀착되면서 좁은 세그먼트 상단이 삐죽해지지 않도록 함
    final r = math.min(targetR, fillW * 0.32);
    if (l > r + 1e-4) {
      final dy = math.sqrt(
        math.max(0.0, (fillW - 2 * r) * (2 * l - fillW)),
      );
      final yCenter = l - dy;
      final thetaTop = math.atan2(yCenter - l, (fillW - r) - l);
      return (r: r, yCenter: yCenter, thetaTop: thetaTop);
    }
    final cappedR = math.max(0.0, fillW - l).clamp(0.0, maxHalfH);
    return (r: cappedR, yCenter: cappedR, thetaTop: -math.pi / 2);
  }

  /// 세그먼트 왼쪽/오른쪽 모서리 곡률과 C1 연속으로 이어지는 채움 Path 생성
  static Path _buildFillPath({
    required double x0,
    required double segW,
    required double fillW,
    required double h,
    required double innerR,
    required double leftTopR,
    required double leftBottomR,
    required double rightTopR,
    required double rightBottomR,
  }) {
    final halfH = h / 2;
    final lt = leftTopR.clamp(0.0, halfH);
    final lb = leftBottomR.clamp(0.0, halfH);
    final top = _solveCornerArc(
      segW: segW,
      fillW: fillW,
      maxHalfH: halfH,
      innerR: innerR,
      leftR: lt,
      rightR: rightTopR,
    );
    final bot = _solveCornerArc(
      segW: segW,
      fillW: fillW,
      maxHalfH: halfH,
      innerR: innerR,
      leftR: lb,
      rightR: rightBottomR,
    );

    final path = Path();
    // 1. 좌측 상단 시작점 및 좌상단 호
    if (lt > 1e-4) {
      final sweep = top.thetaTop + math.pi;
      path.moveTo(x0, lt);
      if (sweep > 1e-4) {
        path.arcTo(
          Rect.fromCircle(center: Offset(x0 + lt, lt), radius: lt),
          math.pi,
          sweep,
          false,
        );
      }
    } else {
      path.moveTo(x0, 0);
    }

    // 2. 우상단 호 (thetaTop -> 0)
    if (top.r > 1e-4) {
      path.arcTo(
        Rect.fromCircle(
          center: Offset(x0 + fillW - top.r, top.yCenter),
          radius: top.r,
        ),
        top.thetaTop,
        -top.thetaTop,
        false,
      );
    } else {
      path.lineTo(x0 + fillW, 0);
    }

    // 3. 우측 수직선 및 우하단 호 (0 -> thetaBot)
    final thetaBot = -bot.thetaTop;
    if (bot.r > 1e-4) {
      path.arcTo(
        Rect.fromCircle(
          center: Offset(x0 + fillW - bot.r, h - bot.yCenter),
          radius: bot.r,
        ),
        0,
        thetaBot,
        false,
      );
    } else {
      path.lineTo(x0 + fillW, h);
    }

    // 4. 좌하단 호 (thetaBot -> pi)
    if (lb > 1e-4) {
      final sweep = math.pi - thetaBot;
      if (sweep > 1e-4) {
        path.arcTo(
          Rect.fromCircle(center: Offset(x0 + lb, h - lb), radius: lb),
          thetaBot,
          sweep,
          false,
        );
      }
    } else {
      path.lineTo(x0, h);
    }

    path.close();
    return path;
  }

  /// 카드 우측 바깥 곡률(outerR) 구간 안으로 들어온 중간/앞쪽 세그먼트의
  /// 한쪽 모서리(상단 또는 하단)를 outerR 원과 C1 내접으로 잇는 기하 파라미터 계산.
  static ({
    double leftR,
    double yL,
    double thetaL,
    bool useOuterArc,
    double rightR,
    double yR,
    double thetaR,
  }) _solveRightOuterEdge({
    required double x0,
    required double x1,
    required double totalW,
    required bool isFirst,
    required double outerR,
    required double rL,
    required double rR,
  }) {
    if (x1 <= totalW - outerR + rR) {
      final rl = isFirst ? outerR : rL;
      return (
        leftR: rl,
        yL: rl,
        thetaL: -math.pi / 2,
        useOuterArc: false,
        rightR: rR,
        yR: rR,
        thetaR: -math.pi / 2,
      );
    }
    final rr = math.min(rR, outerR - 1e-3);
    final dxR = (x1 - rr) - (totalW - outerR);
    final maxDxR = math.max(0.0, outerR - rr);
    final dyR = dxR < maxDxR ? math.sqrt(maxDxR * maxDxR - dxR * dxR) : 0.0;
    final yR = outerR - dyR;
    final thetaR = math.atan2(-dyR, dxR);
    if (!isFirst && x0 + rL > totalW - outerR) {
      final rl = math.min(rL, outerR - 1e-3);
      final dxL = (x0 + rl) - (totalW - outerR);
      final maxDxL = math.max(0.0, outerR - rl);
      final dyL = dxL < maxDxL ? math.sqrt(maxDxL * maxDxL - dxL * dxL) : 0.0;
      final yL = outerR - dyL;
      final rawThetaL = math.atan2(-dyL, dxL);
      final thetaL = math.min(rawThetaL, thetaR);
      return (
        leftR: rl,
        yL: yL,
        thetaL: thetaL,
        useOuterArc: thetaR > thetaL + 1e-4,
        rightR: rr,
        yR: yR,
        thetaR: thetaR,
      );
    }
    final rl = isFirst ? outerR : rL;
    return (
      leftR: rl,
      yL: rl,
      thetaL: -math.pi / 2,
      useOuterArc: thetaR > -math.pi / 2 + 1e-4,
      rightR: rr,
      yR: yR,
      thetaR: thetaR,
    );
  }

  /// 우측 바깥 곡률(outerR) 구간 안으로 들어온 세그먼트 Path 생성 (C1 연속 내접 호)
  static Path _buildOuterAwareSegmentPath({
    required double x0,
    required double segW,
    required double totalW,
    required double h,
    required bool isFirst,
    required double leftTopR,
    required double leftBottomR,
    required double rightTopR,
    required double rightBottomR,
    required double topOuterR,
    required double bottomOuterR,
  }) {
    final x1 = x0 + segW;
    final top = _solveRightOuterEdge(
      x0: x0,
      x1: x1,
      totalW: totalW,
      isFirst: isFirst,
      outerR: topOuterR,
      rL: leftTopR,
      rR: rightTopR,
    );
    final bot = _solveRightOuterEdge(
      x0: x0,
      x1: x1,
      totalW: totalW,
      isFirst: isFirst,
      outerR: bottomOuterR,
      rL: leftBottomR,
      rR: rightBottomR,
    );

    final path = Path();
    // 1. 좌상단 호
    if (top.leftR > 1e-4) {
      final sweep = top.thetaL + math.pi;
      path.moveTo(x0, top.yL);
      if (sweep > 1e-4) {
        path.arcTo(
          Rect.fromCircle(
            center: Offset(x0 + top.leftR, top.yL),
            radius: top.leftR,
          ),
          math.pi,
          sweep,
          false,
        );
      }
    } else {
      path.moveTo(x0, 0);
    }

    // 2. 우상단 외곽 내접 호 (필요 시)
    if (top.useOuterArc) {
      path.arcTo(
        Rect.fromCircle(
          center: Offset(totalW - topOuterR, topOuterR),
          radius: topOuterR,
        ),
        top.thetaL,
        top.thetaR - top.thetaL,
        false,
      );
    }

    // 3. 우상단 호 (thetaR -> 0)
    if (top.rightR > 1e-4) {
      path.arcTo(
        Rect.fromCircle(
          center: Offset(x1 - top.rightR, top.yR),
          radius: top.rightR,
        ),
        top.thetaR,
        -top.thetaR,
        false,
      );
    } else {
      path.lineTo(x1, 0);
    }

    // 4. 우하단 호 (0 -> thetaBotR)
    final thetaBotR = -bot.thetaR;
    final thetaBotL = -bot.thetaL;
    if (bot.rightR > 1e-4) {
      path.arcTo(
        Rect.fromCircle(
          center: Offset(x1 - bot.rightR, h - bot.yR),
          radius: bot.rightR,
        ),
        0,
        thetaBotR,
        false,
      );
    } else {
      path.lineTo(x1, h);
    }

    // 5. 우하단 외곽 내접 호 (필요 시)
    if (bot.useOuterArc) {
      path.arcTo(
        Rect.fromCircle(
          center: Offset(totalW - bottomOuterR, h - bottomOuterR),
          radius: bottomOuterR,
        ),
        thetaBotR,
        thetaBotL - thetaBotR,
        false,
      );
    }

    // 6. 좌하단 호 (thetaBotL -> pi)
    if (bot.leftR > 1e-4) {
      final sweep = math.pi - thetaBotL;
      if (sweep > 1e-4) {
        path.arcTo(
          Rect.fromCircle(
            center: Offset(x0 + bot.leftR, h - bot.yL),
            radius: bot.leftR,
          ),
          thetaBotL,
          sweep,
          false,
        );
      }
    } else {
      path.lineTo(x0, h);
    }

    path.close();
    return path;
  }

  /// 세그먼트 자체(배경/클립)의 Path 생성.
  /// 양 끝 세그먼트(isFirst / isLast) 및 바깥 큰 곡률 구간에 걸친 중간 세그먼트 모두
  /// 바깥 큰 곡률과 안쪽 틈 곡률이 C1 연속(내접원 접선)으로 이어지도록 구성.
  static Path _buildSegmentPath({
    required double x0,
    required double segW,
    required double totalW,
    required double h,
    required bool isFirst,
    required bool isLast,
    required double innerR,
    required Radius topLeftR,
    required Radius bottomLeftR,
    required Radius topRightR,
    required Radius bottomRightR,
    required double effectiveTopOuterR,
    required double effectiveBottomOuterR,
  }) {
    if (isFirst && isLast) {
      return Path()..addRect(Rect.fromLTWH(x0, 0, segW, h));
    }
    final x1 = x0 + segW;
    if (isFirst) {
      if (segW >= effectiveTopOuterR + topRightR.x &&
          x1 > totalW - effectiveTopOuterR + topRightR.x) {
        return _buildOuterAwareSegmentPath(
          x0: x0,
          segW: segW,
          totalW: totalW,
          h: h,
          isFirst: true,
          leftTopR: effectiveTopOuterR,
          leftBottomR: effectiveBottomOuterR,
          rightTopR: topRightR.x,
          rightBottomR: bottomRightR.x,
          topOuterR: effectiveTopOuterR,
          bottomOuterR: effectiveBottomOuterR,
        );
      }
      return _buildFillPath(
        x0: x0,
        segW: segW,
        fillW: segW,
        h: h,
        innerR: innerR,
        leftTopR: effectiveTopOuterR,
        leftBottomR: effectiveBottomOuterR,
        rightTopR: topRightR.x,
        rightBottomR: bottomRightR.x,
      );
    }
    if (isLast) {
      final base = _buildFillPath(
        x0: 0,
        segW: segW,
        fillW: segW,
        h: h,
        innerR: innerR,
        leftTopR: effectiveTopOuterR,
        leftBottomR: effectiveBottomOuterR,
        rightTopR: topLeftR.x,
        rightBottomR: bottomLeftR.x,
      );
      // x -> (x0 + segW) - x 수평 반전으로 우측 바깥 곡률과 좌측 틈 곡률을 대칭 생성
      final mirror = Float64List.fromList(<double>[
        -1, 0, 0, 0,
        0, 1, 0, 0,
        0, 0, 1, 0,
        x0 + segW, 0, 0, 1,
      ]);
      return base.transform(mirror);
    }
    final entersRightOuter = x1 > totalW - effectiveTopOuterR + topRightR.x ||
        x1 > totalW - effectiveBottomOuterR + bottomRightR.x;
    if (entersRightOuter) {
      return _buildOuterAwareSegmentPath(
        x0: x0,
        segW: segW,
        totalW: totalW,
        h: h,
        isFirst: false,
        leftTopR: topLeftR.x,
        leftBottomR: bottomLeftR.x,
        rightTopR: topRightR.x,
        rightBottomR: bottomRightR.x,
        topOuterR: effectiveTopOuterR,
        bottomOuterR: effectiveBottomOuterR,
      );
    }
    final entersLeftOuter = x0 < effectiveTopOuterR - topLeftR.x ||
        x0 < effectiveBottomOuterR - bottomLeftR.x;
    if (entersLeftOuter) {
      final base = _buildOuterAwareSegmentPath(
        x0: totalW - x1,
        segW: segW,
        totalW: totalW,
        h: h,
        isFirst: false,
        leftTopR: topRightR.x,
        leftBottomR: bottomRightR.x,
        rightTopR: topLeftR.x,
        rightBottomR: bottomLeftR.x,
        topOuterR: effectiveTopOuterR,
        bottomOuterR: effectiveBottomOuterR,
      );
      final mirror = Float64List.fromList(<double>[
        -1, 0, 0, 0,
        0, 1, 0, 0,
        0, 0, 1, 0,
        totalW, 0, 0, 1,
      ]);
      return base.transform(mirror);
    }
    return Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x0, 0, segW, h),
          topLeft: topLeftR,
          bottomLeft: bottomLeftR,
          topRight: topRightR,
          bottomRight: bottomRightR,
        ),
      );
  }

  /// 카드형 칼로리 바에서 밝은 채움(하양/초록)이 실제로 칠해지는 영역 Path를 반환 (세그먼트 사이 틈 및 빨간 초과 구간 제외)
  static Path buildLightFillPath({
    required Size size,
    required double actual,
    required NutrientRange range,
    double? bottomOuterRadius,
  }) {
    final result = Path();
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return result;
    final layout = TargetRangeTrack.computeLayout(
      actual: actual,
      minTarget: range.min,
      maxTarget: range.max,
    );
    final segments = layout.segments;
    final n = segments.length;
    if (n == 0) return result;
    const innerR = Radius.circular(AppSpacing.bentoInnerRadius);
    const topOuterR = AppSpacing.bentoOuterRadius;
    final bottomOuterR = bottomOuterRadius ?? AppSpacing.bentoOuterRadius;
    final segWidths = _computeSegmentWidths(
      w: w,
      h: h,
      segments: segments,
      isCardBar: true,
    );
    final gapRadii = _computeGapRadii(
      segWidths: segWidths,
      maxInnerR: innerR.x,
    );
    var cursorX = 0.0;
    for (var i = 0; i < n; i++) {
      final seg = segments[i];
      final segW = segWidths[i];
      if (seg.kind == TargetRangeSegmentKind.over) break;
      if (segW > 0.5 && seg.fillFrac > 0.0) {
        final fillW = segW * seg.fillFrac;
        if (fillW > 0.5) {
          final isFirst = i == 0;
          final isLast = i == n - 1;
          final topLeftR = isFirst ? Radius.zero : gapRadii[i - 1];
          final bottomLeftR = topLeftR;
          final topRightR = isLast ? Radius.zero : gapRadii[i];
          final bottomRightR = topRightR;
          final leftTopR = isFirst ? topOuterR : topLeftR.x;
          final leftBottomR = isFirst ? bottomOuterR : bottomLeftR.x;
          final rightTopR = isLast ? topOuterR : topRightR.x;
          final rightBottomR = isLast ? bottomOuterR : bottomRightR.x;
          final segPath = _buildSegmentPath(
            x0: cursorX,
            segW: segW,
            totalW: w,
            h: h,
            isFirst: isFirst,
            isLast: isLast,
            innerR: innerR.x,
            topLeftR: topLeftR,
            bottomLeftR: bottomLeftR,
            topRightR: topRightR,
            bottomRightR: bottomRightR,
            effectiveTopOuterR: topOuterR,
            effectiveBottomOuterR: bottomOuterR,
          );
          if (seg.fillFrac >= 0.999) {
            result.addPath(segPath, Offset.zero);
          } else {
            final fillPath = _buildFillPath(
              x0: cursorX,
              segW: segW,
              fillW: fillW,
              h: h,
              innerR: innerR.x,
              leftTopR: leftTopR,
              leftBottomR: leftBottomR,
              rightTopR: rightTopR,
              rightBottomR: rightBottomR,
            );
            final clipped = Path.combine(
              PathOperation.intersect,
              segPath,
              fillPath,
            );
            result.addPath(clipped, Offset.zero);
          }
        }
      }
      cursorX += segW + _gap;
    }
    return result;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final layout = TargetRangeTrack.computeLayout(
      actual: actual,
      minTarget: range.min,
      maxTarget: range.max,
    );
    final segments = layout.segments;
    final n = segments.length;
    if (n == 0) return;

    final outerR = isCardBar
        ? const Radius.circular(AppSpacing.bentoOuterRadius)
        : Radius.circular(h / 2);
    final innerR = isCardBar
        ? const Radius.circular(AppSpacing.bentoInnerRadius)
        : Radius.circular((h * 0.28).clamp(1.5, 4.5));
    final segWidths = _computeSegmentWidths(
      w: w,
      h: h,
      segments: segments,
      isCardBar: isCardBar,
    );
    final gapRadii = _computeGapRadii(
      segWidths: segWidths,
      maxInnerR: innerR.x,
    );

    final bottomOuterR = bottomOuterRadius != null
        ? Radius.circular(bottomOuterRadius!)
        : outerR;
    final effectiveTopOuterR = !attachTop ? outerR.x : innerR.x;
    final effectiveBottomOuterR = !attachBottom ? bottomOuterR.x : innerR.x;
    final outerClipRRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, 0, w, h),
      topLeft: !attachTop ? outerR : innerR,
      bottomLeft: !attachBottom ? bottomOuterR : innerR,
      topRight: !attachTop ? outerR : innerR,
      bottomRight: !attachBottom ? bottomOuterR : innerR,
    );
    canvas.save();
    canvas.clipRRect(outerClipRRect);

    final bgPaint = Paint();
    final fillPaint = Paint();
    var cursorX = 0.0;
    for (var i = 0; i < n; i++) {
      final seg = segments[i];
      final segW = segWidths[i];
      final isFirst = i == 0;
      final isLast = i == n - 1;

      final Color bg;
      final Color fill;
      if (isCardBar) {
        switch (seg.kind) {
          case TargetRangeSegmentKind.under:
          case TargetRangeSegmentKind.safe:
            bg = AppColors.surface;
            fill = AppColors.primary;
          case TargetRangeSegmentKind.target:
            bg = Color.alphaBlend(
              Colors.white.withValues(alpha: 0.08),
              AppColors.surface,
            );
            fill = layout.isOver ? AppColors.primary : AppColors.paletteGreen;
          case TargetRangeSegmentKind.over:
            bg = Color.alphaBlend(
              AppColors.danger.withValues(alpha: 0.18),
              AppColors.surface,
            );
            fill = AppColors.danger;
        }
      } else {
        switch (seg.kind) {
          case TargetRangeSegmentKind.under:
          case TargetRangeSegmentKind.safe:
            bg = Colors.white.withValues(alpha: 0.11);
            fill = accentColor;
          case TargetRangeSegmentKind.target:
            bg = Colors.white.withValues(alpha: 0.22);
            fill = layout.isOver ? accentColor : AppColors.paletteGreen;
          case TargetRangeSegmentKind.over:
            bg = AppColors.danger.withValues(alpha: 0.20);
            fill = AppColors.danger;
        }
      }

      if (segW > 0.5) {
        final topLeftR = isFirst ? Radius.zero : gapRadii[i - 1];
        final bottomLeftR = topLeftR;
        final topRightR = isLast ? Radius.zero : gapRadii[i];
        final bottomRightR = topRightR;

        final segPath = _buildSegmentPath(
          x0: cursorX,
          segW: segW,
          totalW: w,
          h: h,
          isFirst: isFirst,
          isLast: isLast,
          innerR: innerR.x,
          topLeftR: topLeftR,
          bottomLeftR: bottomLeftR,
          topRightR: topRightR,
          bottomRightR: bottomRightR,
          effectiveTopOuterR: effectiveTopOuterR,
          effectiveBottomOuterR: effectiveBottomOuterR,
        );
        bgPaint.color = bg;
        canvas.drawPath(segPath, bgPaint);

        if (seg.fillFrac > 0.0) {
          final fillW = segW * seg.fillFrac;
          if (fillW > 0.5) {
            fillPaint.color = fill;
            if (seg.fillFrac >= 0.999) {
              canvas.drawPath(segPath, fillPaint);
            } else {
              final leftTopR = isFirst ? effectiveTopOuterR : topLeftR.x;
              final leftBottomR =
                  isFirst ? effectiveBottomOuterR : bottomLeftR.x;
              final rightTopR = isLast ? effectiveTopOuterR : topRightR.x;
              final rightBottomR =
                  isLast ? effectiveBottomOuterR : bottomRightR.x;
              final fillPath = _buildFillPath(
                x0: cursorX,
                segW: segW,
                fillW: fillW,
                h: h,
                innerR: innerR.x,
                leftTopR: leftTopR,
                leftBottomR: leftBottomR,
                rightTopR: rightTopR,
                rightBottomR: rightBottomR,
              );
              canvas.save();
              canvas.clipPath(segPath);
              canvas.drawPath(fillPath, fillPaint);
              canvas.restore();
            }
          }
        }
      }
      cursorX += segW + _gap;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _InsetSegmentedBarPainter oldDelegate) {
    return oldDelegate.actual != actual ||
        oldDelegate.range != range ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.status != status ||
        oldDelegate.attachTop != attachTop ||
        oldDelegate.attachBottom != attachBottom ||
        oldDelegate.isCardBar != isCardBar ||
        oldDelegate.bottomOuterRadius != bottomOuterRadius;
  }
}

class _LightFillPathClipper extends CustomClipper<Path> {
  const _LightFillPathClipper({
    required this.actual,
    required this.range,
    this.bottomOuterRadius,
  });

  final double actual;
  final NutrientRange range;
  final double? bottomOuterRadius;

  @override
  Path getClip(Size size) {
    return _InsetSegmentedBarPainter.buildLightFillPath(
      size: size,
      actual: actual,
      range: range,
      bottomOuterRadius: bottomOuterRadius,
    );
  }

  @override
  bool shouldReclip(covariant _LightFillPathClipper oldClipper) {
    return oldClipper.actual != actual ||
        oldClipper.range != range ||
        oldClipper.bottomOuterRadius != bottomOuterRadius;
  }
}

/// 칼로리 달성 상태에 따라 은은한 분위기가 바뀌는 통합 카드 그라디언트 배경
class _CalorieAmbientBackgroundPainter extends CustomPainter {
  const _CalorieAmbientBackgroundPainter({
    required this.pos,
    required this.inTargetZone,
    required this.status,
  });

  final double pos;
  final bool inTargetZone;
  final DietGoalStatus status;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = AppColors.surface);

    final Color glowColor;
    final double glowAlpha;
    if (status == DietGoalStatus.over) {
      glowColor = AppColors.danger;
      glowAlpha = 0.22;
    } else if (inTargetZone) {
      glowColor = AppColors.paletteGreen;
      glowAlpha = 0.17;
    } else {
      glowColor = AppColors.primary;
      glowAlpha = 0.07 + (pos.clamp(0.0, 1.0) * 0.03);
    }

    final center = Offset(size.width * (0.22 + pos.clamp(0.0, 1.0) * 0.56), 0);
    final radius = math.max(size.width, size.height) * 0.95;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 1.0,
          colors: [
            glowColor.withValues(alpha: glowAlpha),
            glowColor.withValues(alpha: glowAlpha * 0.28),
            Colors.transparent,
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(covariant _CalorieAmbientBackgroundPainter oldDelegate) {
    return oldDelegate.pos != pos ||
        oldDelegate.inTargetZone != inTargetZone ||
        oldDelegate.status != status;
  }
}
