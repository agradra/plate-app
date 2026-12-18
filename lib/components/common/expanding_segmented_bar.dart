import 'dart:math' as math;
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// `ExpandingSegmentedBar`에 전달하는 아이콘 + 텍스트 쌍 아이템
class SegmentedTabItem<T> {
  const SegmentedTabItem({
    required this.value,
    required this.label,
    required this.iconBuilder,
    this.key,
  });

  final T value;
  final String label;
  final Widget Function(BuildContext context, bool isActive, Color color)
      iconBuilder;
  final Key? key;
}

/// 선택된 항목만 텍스트가 펼쳐지며 가로 폭이 커지고 배경색이 바뀌는 세그먼트 바
/// - 전체 바의 외곽 가로 크기는 항상 고정되고, 탄성 오버슈트 시 다른 버튼들이 자연스럽게 살짝 압축됨
class ExpandingSegmentedBar<T> extends StatefulWidget {
  const ExpandingSegmentedBar({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.gap = 4.0,
    this.height = 42.0,
    this.outerRadius = AppSpacing.radiusFull,
    this.innerRadius = 8.0,
    this.spring = AppMotion.expandSpring,
    this.activeBackgroundColor,
    this.inactiveBackgroundColor,
    this.activeForegroundColor,
    this.inactiveForegroundColor,
  });

  final List<SegmentedTabItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final double gap;
  final double height;
  final double outerRadius;
  final double innerRadius;
  final SpringDescription spring;
  final Color? activeBackgroundColor;
  final Color? inactiveBackgroundColor;
  final Color? activeForegroundColor;
  final Color? inactiveForegroundColor;

  @override
  State<ExpandingSegmentedBar<T>> createState() =>
      _ExpandingSegmentedBarState<T>();
}

class _ExpandingSegmentedBarState<T> extends State<ExpandingSegmentedBar<T>>
    with TickerProviderStateMixin {
  static const double _inactiveWidth = 46.0;
  static const double _labelGap = 6.0;
  static const double _activeExtraPadding = 4.0;

  late List<AnimationController> _controllers;
  late Listenable _mergedAnimation;
  String? _cachedLabelKey;
  double _cachedMaxLabelWidth = 0.0;

  @override
  void initState() {
    super.initState();
    _controllers = _createControllers();
    _mergedAnimation = Listenable.merge(_controllers);
  }

  List<AnimationController> _createControllers() {
    return List.generate(
      widget.items.length,
      (i) => AnimationController.unbounded(
        vsync: this,
        value: widget.items[i].value == widget.selectedValue ? 1.0 : 0.0,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant ExpandingSegmentedBar<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.items.length != _controllers.length) {
      for (final controller in _controllers) {
        controller.dispose();
      }
      _controllers = _createControllers();
      _mergedAnimation = Listenable.merge(_controllers);
      _cachedLabelKey = null;
      return;
    }

    final valuesChanged = List.generate(
      widget.items.length,
      (i) => widget.items[i].value != oldWidget.items[i].value,
    ).any((changed) => changed);

    if (oldWidget.selectedValue != widget.selectedValue || valuesChanged) {
      for (var i = 0; i < widget.items.length; i++) {
        final targetActive = widget.items[i].value == widget.selectedValue;
        _animateController(_controllers[i], targetActive);
      }
    }
  }

  void _animateController(AnimationController controller, bool active) {
    final target = active ? 1.0 : 0.0;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final effectiveSpring =
        disableAnimations ? AppMotion.reducedOf(widget.spring) : widget.spring;

    final simulation = SpringSimulation(
      effectiveSpring,
      controller.value,
      target,
      controller.velocity,
      tolerance: AppMotion.springTolerance,
    );
    controller.animateWith(simulation);
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  BorderRadius _borderRadiusFor(int index) {
    final effectiveOuterRadius = widget.outerRadius.clamp(0.0, widget.height / 2);
    final effectiveInnerRadius = widget.innerRadius.clamp(0.0, widget.height / 2);

    if (widget.items.length <= 1) {
      return BorderRadius.circular(effectiveOuterRadius);
    }
    if (index == 0) {
      return BorderRadius.horizontal(
        left: Radius.circular(effectiveOuterRadius),
        right: Radius.circular(effectiveInnerRadius),
      );
    }
    if (index == widget.items.length - 1) {
      return BorderRadius.horizontal(
        left: Radius.circular(effectiveInnerRadius),
        right: Radius.circular(effectiveOuterRadius),
      );
    }
    return BorderRadius.circular(effectiveInnerRadius);
  }

  double _measureMaxLabelWidth(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final cacheKey =
        '${widget.items.map((e) => e.label).join('\u0000')}|${textScaler.scale(14.0)}|${direction.name}';
    if (_cachedLabelKey == cacheKey) {
      return _cachedMaxLabelWidth;
    }

    var maxWidth = 0.0;
    for (final item in widget.items) {
      final painter = TextPainter(
        text: TextSpan(text: item.label, style: AppTypography.label),
        maxLines: 1,
        textDirection: direction,
        textScaler: textScaler,
      )..layout();
      if (painter.width > maxWidth) {
        maxWidth = painter.width;
      }
      painter.dispose();
    }

    _cachedLabelKey = cacheKey;
    _cachedMaxLabelWidth = maxWidth;
    return maxWidth;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return SizedBox(height: widget.height);
    }

    final activeBg = widget.activeBackgroundColor ?? AppColors.primary;
    final inactiveBg = widget.inactiveBackgroundColor ?? AppColors.surface;
    final activeFg = widget.activeForegroundColor ?? AppColors.textOnAccent;
    final inactiveFg = widget.inactiveForegroundColor ?? AppColors.textSecondary;

    final maxLabelWidth = _measureMaxLabelWidth(context);
    final extraWidth =
        (_labelGap + maxLabelWidth + _activeExtraPadding).ceilToDouble();
    final totalButtonsWidth =
        widget.items.length * _inactiveWidth + extraWidth;
    final totalBarWidth = totalButtonsWidth +
        math.max(0, widget.items.length - 1) * widget.gap;

    return SizedBox(
      width: totalBarWidth,
      height: widget.height,
      child: AnimatedBuilder(
        animation: _mergedAnimation,
        builder: (context, _) {
          final desiredWidths = List<double>.generate(widget.items.length, (i) {
            final rawT = math.max(0.0, _controllers[i].value);
            return _inactiveWidth + extraWidth * rawT;
          });
          final totalDesired =
              desiredWidths.fold<double>(0.0, (sum, w) => sum + w);

          return Row(
            mainAxisSize: MainAxisSize.max,
            children: [
              for (var i = 0; i < widget.items.length; i++) ...[
                if (i > 0) SizedBox(width: widget.gap),
                _buildSegment(
                  context: context,
                  index: i,
                  width: totalDesired > 0
                      ? totalButtonsWidth * (desiredWidths[i] / totalDesired)
                      : totalButtonsWidth / widget.items.length,
                  rawT: _controllers[i].value,
                  activeBg: activeBg,
                  inactiveBg: inactiveBg,
                  activeFg: activeFg,
                  inactiveFg: inactiveFg,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildSegment({
    required BuildContext context,
    required int index,
    required double width,
    required double rawT,
    required Color activeBg,
    required Color inactiveBg,
    required Color activeFg,
    required Color inactiveFg,
  }) {
    final item = widget.items[index];
    final isActive = item.value == widget.selectedValue;
    final clampedT = rawT.clamp(0.0, 1.0);
    final bgColor = Color.lerp(inactiveBg, activeBg, clampedT)!;
    final fgColor = Color.lerp(inactiveFg, activeFg, clampedT)!;

    return KeyedSubtree(
      key: item.key,
      child: Semantics(
        button: true,
        selected: isActive,
        label: item.label,
        child: GestureDetector(
          onTap: () => widget.onChanged(item.value),
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: width,
          height: widget.height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: _borderRadiusFor(index),
          ),
          alignment: Alignment.center,
          child: OverflowBox(
            maxWidth: double.infinity,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                item.iconBuilder(context, isActive, fgColor),
                ClipRect(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: clampedT,
                    child: Opacity(
                      opacity: clampedT,
                      child: Padding(
                        padding: const EdgeInsets.only(left: _labelGap),
                        child: Text(
                          item.label,
                          maxLines: 1,
                          softWrap: false,
                          style: AppTypography.label.copyWith(
                            color: fgColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
