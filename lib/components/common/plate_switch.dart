import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// Framer Motion 스타일의 스프링·스트레치 모션을 구현한 스위치 컴포넌트
///
/// - **누름 스트레치**: 손가락으로 누르고 있는 동안 먼 쪽 끝을 고정한 채 썸이 반대쪽으로 늘어납니다.
/// - **임계 감쇠 글라이드**: 토글 시 오버슈트 없이 매끄럽게 안착합니다.
/// - **관성 스쿼시·스트레치**: 이동 중 `scaleX`는 `1 -> 1.18 -> 1`, `scaleY`는 `1 -> 0.88 -> 1`로 질감을 표현합니다.
///   (길게 눌러 이미 늘어난 직후에는 이중 가로 확장을 막기 위해 `scaleX`만 생략합니다.)
/// - **접근성 모션 축소**: `disableAnimations` 활성화 시 즉시 스냅되며 스트레치를 생략합니다.
class PlateSwitch extends StatefulWidget {
  const PlateSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.semanticsLabel,
    this.activeTrackColor = AppColors.primary,
    this.inactiveTrackColor = AppColors.surfaceElevated,
    this.activeThumbColor = AppColors.textOnAccent,
    this.inactiveThumbColor = AppColors.textSecondary,
    this.trackWidth = 46.0,
    this.trackHeight = 26.0,
    this.padding = 3.0,
    this.stretch = 5.5,
  })  : assert(padding >= _PlateSwitchState._borderWidth),
        assert(trackHeight > padding * 2),
        assert(trackWidth > trackHeight),
        assert(stretch >= 0 && stretch <= (trackWidth - trackHeight));

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? label;
  final String? semanticsLabel;
  final Color activeTrackColor;
  final Color inactiveTrackColor;
  final Color activeThumbColor;
  final Color inactiveThumbColor;
  final double trackWidth;
  final double trackHeight;
  final double padding;
  final double stretch;

  @override
  State<PlateSwitch> createState() => _PlateSwitchState();
}

class _PlateSwitchState extends State<PlateSwitch> with TickerProviderStateMixin {
  static const double _borderWidth = 1.0;

  static final SpringDescription _glideSpring =
      SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 380.0,
    ratio: 1.0,
  );

  static final SpringDescription _snappySpring =
      SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 620.0,
    ratio: 0.92,
  );

  late final AnimationController _xController;
  late final AnimationController _widthController;
  late final AnimationController _motionController;
  late final Animation<double> _scaleXAnimation;
  late final Animation<double> _scaleYAnimation;
  late final Listenable _thumbAnimation;

  bool _pressed = false;
  bool _reduceMotion = false;
  bool _stretchedFromHold = false;

  double get _thumbSize => widget.trackHeight - widget.padding * 2;
  double get _travel => widget.trackWidth - widget.padding * 2 - _thumbSize;
  bool get _disabled => widget.onChanged == null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void initState() {
    super.initState();
    _xController = AnimationController.unbounded(
      vsync: this,
      value: widget.value ? _travel : 0.0,
    );
    _widthController = AnimationController.unbounded(
      vsync: this,
      value: _thumbSize,
    );
    _motionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _stretchedFromHold = false;
        }
      });
    _thumbAnimation = Listenable.merge([
      _xController,
      _widthController,
      _motionController,
    ]);
    _scaleXAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.18)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.18, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 60,
      ),
    ]).animate(_motionController);
    _scaleYAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.88)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.88, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 60,
      ),
    ]).animate(_motionController);
  }

  @override
  void didUpdateWidget(PlateSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduceMotion = _reduceMotion;

    if (oldWidget.value != widget.value) {
      if (!reduceMotion) {
        _motionController.forward(from: 0.0);
      }
    }

    final geometryOrStateChanged = oldWidget.value != widget.value ||
        oldWidget.onChanged != widget.onChanged ||
        oldWidget.trackWidth != widget.trackWidth ||
        oldWidget.trackHeight != widget.trackHeight ||
        oldWidget.padding != widget.padding ||
        oldWidget.stretch != widget.stretch;

    if (geometryOrStateChanged) {
      if (_disabled) {
        _pressed = false;
      }
      _syncSprings(reduceMotion: reduceMotion);
    }
  }

  @override
  void dispose() {
    _xController.dispose();
    _widthController.dispose();
    _motionController.dispose();
    super.dispose();
  }

  void _syncSprings({required bool reduceMotion}) {
    final extra = (_pressed && !reduceMotion && !_disabled)
        ? widget.stretch
        : 0.0;
    final targetX = widget.value ? (_travel - extra) : 0.0;
    final targetWidth = _thumbSize + extra;

    _animateSpring(_xController, _glideSpring, targetX, reduceMotion);
    _animateSpring(_widthController, _snappySpring, targetWidth, reduceMotion);
  }

  void _animateSpring(
    AnimationController controller,
    SpringDescription spring,
    double target,
    bool reduceMotion,
  ) {
    if (reduceMotion) {
      controller.stop();
      controller.value = target;
      return;
    }
    controller.animateWith(
      SpringSimulation(
        spring,
        controller.value,
        target,
        controller.velocity,
        tolerance: AppMotion.springTolerance,
      ),
    );
  }

  void _handleTapDown(TapDownDetails details) {
    if (_disabled) return;
    _pressed = true;
    _stretchedFromHold = false;
    _syncSprings(reduceMotion: _reduceMotion);
  }

  void _handleTapUp(TapUpDetails details) {
    if (_disabled) return;
    _stretchedFromHold =
        _widthController.value > _thumbSize + widget.stretch * 0.45;
    _pressed = false;
    HapticFeedback.selectionClick();
    _syncSprings(reduceMotion: _reduceMotion);
    widget.onChanged?.call(!widget.value);
  }

  void _handleTapCancel() {
    if (!_pressed || !mounted) return;
    _pressed = false;
    _syncSprings(reduceMotion: _reduceMotion);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = _reduceMotion;
    final colorDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 180);
    final innerWidth = widget.trackWidth - widget.padding * 2;
    final thumbHeight = _thumbSize;
    final maxWidth = thumbHeight + widget.stretch;

    final track = AnimatedContainer(
      duration: colorDuration,
      curve: Curves.easeOut,
      width: widget.trackWidth,
      height: widget.trackHeight,
      padding: EdgeInsets.all(widget.padding - _borderWidth),
      decoration: BoxDecoration(
        color:
            widget.value ? widget.activeTrackColor : widget.inactiveTrackColor,
        borderRadius: BorderRadius.circular(widget.trackHeight / 2),
        border: Border.all(
          color: widget.value ? Colors.transparent : AppColors.border,
          width: _borderWidth,
        ),
      ),
      child: SizedBox(
        width: innerWidth,
        height: thumbHeight,
        child: AnimatedBuilder(
          animation: _thumbAnimation,
          builder: (context, _) {
            final currentWidth =
                _widthController.value.clamp(thumbHeight, maxWidth);
            final currentX =
                _xController.value.clamp(0.0, innerWidth - currentWidth);

            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: currentX,
                  top: 0.0,
                  width: currentWidth,
                  height: thumbHeight,
                  child: Transform.scale(
                    key: const Key('plate_switch_thumb_scale'),
                    scaleX:
                        _stretchedFromHold ? 1.0 : _scaleXAnimation.value,
                    scaleY: _scaleYAnimation.value,
                    alignment: Alignment.center,
                    child: AnimatedContainer(
                      key: const Key('plate_switch_thumb'),
                      duration: colorDuration,
                      curve: Curves.easeOut,
                      decoration: BoxDecoration(
                        color: widget.value
                            ? widget.activeThumbColor
                            : widget.inactiveThumbColor,
                        borderRadius: BorderRadius.circular(thumbHeight / 2),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );

    final content = widget.label == null
        ? track
        : Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              track,
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  widget.label!,
                  style: AppTypography.body,
                ),
              ),
            ],
          );

    return Semantics(
      toggled: widget.value,
      enabled: !_disabled,
      label: widget.semanticsLabel ?? widget.label,
      onTap: _disabled ? null : () => widget.onChanged?.call(!widget.value),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _disabled ? null : _handleTapDown,
        onTapUp: _disabled ? null : _handleTapUp,
        onTapCancel: _disabled ? null : _handleTapCancel,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6.0),
          child: AnimatedOpacity(
            opacity: _disabled ? 0.45 : 1.0,
            duration: reduceMotion ? Duration.zero : AppMotion.fast,
            child: content,
          ),
        ),
      ),
    );
  }
}
