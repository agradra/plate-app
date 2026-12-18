import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_ui_primitives.dart';
import 'macro_ratio_dialogs.dart';
import 'macro_sub_ratio_panel.dart';

enum _ExpandedMacroSection { none, carbs, fat }

/// 탄·단·지 일자바 + 드래그 컨트롤 핸들 + 숫자 비율 입력 + 하위 영양소(당류 / 포화·트랜스지방) 확장 카드
class MacroRatioBar extends StatefulWidget {
  const MacroRatioBar({
    super.key,
    required this.settings,
    required this.onChangeMacroRatios,
    required this.onResetMacroRatios,
    required this.onChangeSugarRatio,
    required this.onChangeFatSubRatios,
  });

  final DietSettings settings;
  final void Function({
    required int carbs,
    required int protein,
    required int fat,
  }) onChangeMacroRatios;
  final VoidCallback onResetMacroRatios;
  final ValueChanged<int> onChangeSugarRatio;
  final void Function({int? saturated, int? trans}) onChangeFatSubRatios;

  @override
  State<MacroRatioBar> createState() => _MacroRatioBarState();
}

class _MacroRatioBarState extends State<MacroRatioBar> {
  _ExpandedMacroSection _expanded = _ExpandedMacroSection.none;
  double? _dragBoundary1X;
  double? _dragBoundary2X;

  void _toggleSection(_ExpandedMacroSection section) {
    setState(() {
      _expanded = _expanded == section ? _ExpandedMacroSection.none : section;
    });
  }

  Future<void> _openPercentDialog({
    required String title,
    required int initialValue,
    required int maxValue,
    required ValueChanged<int> onSubmit,
  }) async {
    final result = await showPercentInputDialog(
      context,
      title: title,
      initialValue: initialValue,
      maxValue: maxValue,
    );
    if (!mounted || result == null) return;
    onSubmit(result);
  }

  Future<void> _openMacroNumericDialog() async {
    final s = widget.settings;
    final result = await showMacroNumericDialog(
      context,
      initialCarbs: s.carbsPercent,
      initialProtein: s.proteinPercent,
      initialFat: s.fatPercent,
    );
    if (!mounted || result == null) return;
    widget.onChangeMacroRatios(
      carbs: result.carbs,
      protein: result.protein,
      fat: result.fat,
    );
  }

  void _updateFirstBoundary(double nextX, double barWidth) {
    if (barWidth <= 0) return;
    final s = widget.settings;
    // 지방이 90% 초과 등 극단적인 비율에서도 clamp 하한<=상한을 보장
    final availableForCarbsAndProtein = (100 - s.fatPercent).clamp(0, 100);
    final minCarbs = math.min(5, availableForCarbsAndProtein);
    final maxCarbs = math.max(minCarbs, availableForCarbsAndProtein - 5);
    final nextCarbs =
        ((nextX / barWidth) * 100.0).round().clamp(minCarbs, maxCarbs);
    final nextProtein = (100 - s.fatPercent - nextCarbs).clamp(0, 100);
    widget.onChangeMacroRatios(
      carbs: nextCarbs,
      protein: nextProtein,
      fat: s.fatPercent,
    );
  }

  void _updateSecondBoundary(double nextX, double barWidth) {
    if (barWidth <= 0) return;
    final s = widget.settings;
    final rawBoundary = ((nextX / barWidth) * 100.0).round().clamp(0, 95);
    // 100/0/0 상태에서 왼쪽으로 드래그할 때도 잠기지 않고 탄수화물을 줄여 빠져나올 수 있게 처리
    if (s.carbsPercent >= 95 && s.proteinPercent == 0 && rawBoundary < s.carbsPercent) {
      final nextFat = (100 - rawBoundary).clamp(5, 100);
      final nextCarbs = (100 - nextFat).clamp(0, 95);
      widget.onChangeMacroRatios(
        carbs: nextCarbs,
        protein: 0,
        fat: nextFat,
      );
      return;
    }
    final minBoundary = math.min(s.carbsPercent + 5, 100);
    final maxBoundary = math.max(minBoundary, 95);
    final boundaryPct = rawBoundary.clamp(minBoundary, maxBoundary);
    final nextProtein = (boundaryPct - s.carbsPercent).clamp(0, 100);
    final nextFat = (100 - boundaryPct).clamp(0, 100);
    widget.onChangeMacroRatios(
      carbs: s.carbsPercent,
      protein: nextProtein,
      fat: nextFat,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;

    return PlateSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('탄·단·지 비율', style: AppTypography.titleMedium),
              GestureDetector(
                onTap: widget.onResetMacroRatios,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                  child: const Text('3:2:1 기본', style: AppTypography.caption),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            '핸들을 드래그하거나 바(탄수·지방)를 눌러 세부 비율을 설정하세요',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.md),

          // 인터랙티브 일자바 + 2개의 드래그 핸들
          LayoutBuilder(
            builder: (context, constraints) {
              final barWidth = constraints.maxWidth;
              const barHeight = 32.0;
              const handleHitSize = 36.0;

              final cRatio = s.carbsPercent / 100.0;
              final pRatio = s.proteinPercent / 100.0;
              final fRatio = s.fatPercent / 100.0;

              final firstBoundaryX = barWidth * cRatio;
              final secondBoundaryX = barWidth * (cRatio + pRatio);

              final handle1 = Positioned(
                left: (firstBoundaryX - handleHitSize / 2)
                    .clamp(0.0, math.max(0.0, barWidth - handleHitSize)),
                child: GestureDetector(
                  key: const Key('macro_handle_carbs_protein'),
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (_) {
                    _dragBoundary1X = firstBoundaryX;
                  },
                  onHorizontalDragUpdate: (details) {
                    final nextX = ((_dragBoundary1X ?? firstBoundaryX) +
                            details.delta.dx)
                        .clamp(0.0, barWidth);
                    _dragBoundary1X = nextX;
                    _updateFirstBoundary(nextX, barWidth);
                  },
                  onHorizontalDragEnd: (_) => _dragBoundary1X = null,
                  onHorizontalDragCancel: () => _dragBoundary1X = null,
                  child: const _DragHandle(hitSize: handleHitSize),
                ),
              );

              final handle2 = Positioned(
                left: (secondBoundaryX - handleHitSize / 2)
                    .clamp(0.0, math.max(0.0, barWidth - handleHitSize)),
                child: GestureDetector(
                  key: const Key('macro_handle_protein_fat'),
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (_) {
                    _dragBoundary2X = secondBoundaryX;
                  },
                  onHorizontalDragUpdate: (details) {
                    final nextX = ((_dragBoundary2X ?? secondBoundaryX) +
                            details.delta.dx)
                        .clamp(0.0, barWidth);
                    _dragBoundary2X = nextX;
                    _updateSecondBoundary(nextX, barWidth);
                  },
                  onHorizontalDragEnd: (_) => _dragBoundary2X = null,
                  onHorizontalDragCancel: () => _dragBoundary2X = null,
                  child: const _DragHandle(hitSize: handleHitSize),
                ),
              );

              final handle1OnTop = s.carbsPercent >= 95 && s.fatPercent == 0;

              return SizedBox(
                height: barHeight + 8,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.centerLeft,
                  children: [
                    // 3색 세그먼트 바 (비율이 0%인 세그먼트는 렌더링하지 않아 핸들 좌표와 일치)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      child: SizedBox(
                        height: barHeight,
                        width: barWidth,
                        child: Row(
                          children: [
                            if (s.carbsPercent > 0)
                              _MacroSegment(
                                key: const Key('macro_segment_carbs'),
                                flex: s.carbsPercent,
                                ratio: cRatio,
                                color: AppColors.accentAmber,
                                onTap: () => _toggleSection(
                                  _ExpandedMacroSection.carbs,
                                ),
                              ),
                            if (s.carbsPercent > 0 && s.proteinPercent > 0)
                              Container(width: 2, color: AppColors.surface),
                            if (s.proteinPercent > 0)
                              _MacroSegment(
                                key: const Key('macro_segment_protein'),
                                flex: s.proteinPercent,
                                ratio: pRatio,
                                color: AppColors.accentBlue,
                                onTap: () => _toggleSection(
                                  _ExpandedMacroSection.none,
                                ),
                              ),
                            if ((s.carbsPercent > 0 || s.proteinPercent > 0) &&
                                s.fatPercent > 0)
                              Container(width: 2, color: AppColors.surface),
                            if (s.fatPercent > 0)
                              _MacroSegment(
                                key: const Key('macro_segment_fat'),
                                flex: s.fatPercent,
                                ratio: fRatio,
                                color: AppColors.accentOrange,
                                onTap: () =>
                                    _toggleSection(_ExpandedMacroSection.fat),
                              ),
                          ],
                        ),
                      ),
                    ),

                    if (handle1OnTop) ...[handle2, handle1] else ...[handle1, handle2],
                  ],
                ),
              );
            },
          ),

          const SizedBox(height: AppSpacing.md),

          // 수치 요약 + 탭하여 비율 직접 입력
          Row(
            children: [
              Expanded(
                child: _MacroChip(
                  label: '탄수화물',
                  percent: s.carbsPercent,
                  grams: s.targetCarbsGrams,
                  color: AppColors.accentAmber,
                  isHighlighted: _expanded == _ExpandedMacroSection.carbs,
                  onTap: _openMacroNumericDialog,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MacroChip(
                  label: '단백질',
                  percent: s.proteinPercent,
                  grams: s.targetProteinGrams,
                  color: AppColors.accentBlue,
                  isHighlighted: false,
                  onTap: _openMacroNumericDialog,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MacroChip(
                  label: '지방',
                  percent: s.fatPercent,
                  grams: s.targetFatGrams,
                  color: AppColors.accentOrange,
                  isHighlighted: _expanded == _ExpandedMacroSection.fat,
                  onTap: _openMacroNumericDialog,
                ),
              ),
            ],
          ),

          // 확장 영역: 탄수화물 -> 당류 비율 / 지방 -> 포화지방 + 트랜스지방 비율
          AnimatedSize(
            duration: AppMotion.normal,
            curve: AppMotion.standardCurve,
            child: _expanded == _ExpandedMacroSection.none
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: MacroSubRatioPanel(
                      settings: s,
                      isCarbs: _expanded == _ExpandedMacroSection.carbs,
                      onChangeSugarRatio: widget.onChangeSugarRatio,
                      onChangeFatSubRatios: widget.onChangeFatSubRatios,
                      onRequestPercentDialog: _openPercentDialog,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _MacroSegment extends StatelessWidget {
  const _MacroSegment({
    super.key,
    required this.flex,
    required this.ratio,
    required this.color,
    required this.onTap,
  });

  final int flex;
  final double ratio;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          color: color,
          alignment: Alignment.center,
          child: ratio >= 0.14
              ? Text(
                  '$flex%',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textOnAccent,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

class _DragHandle extends StatelessWidget {
  const _DragHandle({required this.hitSize});

  final double hitSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: hitSize,
      height: hitSize,
      child: Center(
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.background, width: 2.5),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 2,
            height: 8,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ),
      ),
    );
  }
}

class _MacroChip extends StatelessWidget {
  const _MacroChip({
    required this.label,
    required this.percent,
    required this.grams,
    required this.color,
    required this.isHighlighted,
    required this.onTap,
  });

  final String label;
  final int percent;
  final double grams;
  final Color color;
  final bool isHighlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(
            color: isHighlighted ? color : Colors.transparent,
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(label, style: AppTypography.caption),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${grams.round()}g',
              style: AppTypography.label.copyWith(
                fontSize: 15,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              '$percent%',
              style: AppTypography.caption.copyWith(
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
