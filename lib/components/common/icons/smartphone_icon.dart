import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import 'animated_icon_controller.dart';

typedef SmartphoneIconController = AnimatedIconController;

/// Lucide Smartphone SVG 패스 + 진동(buzz)/도트 펄스 + 활성화 시 화면 켜짐 디자인 전환 컴포넌트
class SmartphoneIcon extends StatefulWidget {
  const SmartphoneIcon({
    super.key,
    this.size = 18,
    this.color,
    this.durationScale = 1.0,
    this.isAnimated = true,
    this.isActive = false,
    this.animateOnHover = true,
    this.controller,
  });

  final double size;
  final Color? color;
  final double durationScale;
  final bool isAnimated;
  final bool isActive;
  final bool animateOnHover;
  final SmartphoneIconController? controller;

  @override
  State<SmartphoneIcon> createState() => _SmartphoneIconState();
}

class _SmartphoneIconState extends State<SmartphoneIcon>
    with TickerProviderStateMixin {
  late final AnimationController _buzzController;
  late final AnimationController _dotController;
  late final AnimationController _activeController;

  late final Animation<double> _buzzX;
  late final Animation<double> _buzzRotation;
  late final Animation<double> _dotScale;
  late final CurvedAnimation _activeCurve;

  @override
  void initState() {
    super.initState();

    _buzzController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (600 * widget.durationScale).round()),
    );
    _dotController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (500 * widget.durationScale).round()),
    );
    _activeController = AnimationController(
      vsync: this,
      duration: AppMotion.fast,
      value: widget.isActive ? 1.0 : 0.0,
    );
    _activeCurve = CurvedAnimation(
      parent: _activeController,
      curve: AppMotion.standardCurve,
    );

    // buzzVariants: x [0, -1, 1, -0.5, 0], duration 0.6s, easeInOut
    _buzzX = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -1.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: -0.5)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -0.5, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
    ]).animate(_buzzController);

    // buzzVariants: rotate [0, -4, 4, -2, 0]
    _buzzRotation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -4.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -4.0, end: 4.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 4.0, end: -2.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -2.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
    ]).animate(_buzzController);

    // dotVariants: scale [1, 1.6, 0.9, 1], times [0, 0.35, 0.7, 1]
    _dotScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.6)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.6, end: 0.9)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.9, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 30,
      ),
    ]).animate(_dotController);

    widget.controller?.attach(_start, _stop);
    _repaintListenable = Listenable.merge([
      _buzzController,
      _dotController,
      _activeController,
    ]);
  }

  late final Listenable _repaintListenable;

  @override
  void didUpdateWidget(covariant SmartphoneIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detach(_start);
      widget.controller?.attach(_start, _stop);
    }
    if (oldWidget.isActive != widget.isActive) {
      final disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (disableAnimations) {
        _activeController.value = widget.isActive ? 1.0 : 0.0;
      } else if (widget.isActive) {
        _activeController.forward();
      } else {
        _activeController.reverse();
      }
    }
  }

  void _start() {
    if (!widget.isAnimated) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    _buzzController.forward(from: 0);
    _dotController.forward(from: 0);
  }

  void _stop() {
    _buzzController.reset();
    _dotController.reset();
  }

  @override
  void dispose() {
    widget.controller?.detach(_start);
    _activeCurve.dispose();
    _buzzController.dispose();
    _dotController.dispose();
    _activeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        widget.color ?? IconTheme.of(context).color ?? AppColors.textPrimary;

    final iconWidget = AnimatedBuilder(
      animation: _repaintListenable,
      builder: (context, _) {
        return CustomPaint(
          size: Size.square(widget.size),
          painter: _SmartphoneIconPainter(
            color: effectiveColor,
            buzzX: _buzzX.value,
            buzzRotationDeg: _buzzRotation.value,
            dotScale: _dotScale.value,
            activeProgress: _activeCurve.value,
          ),
        );
      },
    );

    if (!widget.animateOnHover) return iconWidget;

    return MouseRegion(
      onEnter: (_) => _start(),
      child: iconWidget,
    );
  }
}

class _SmartphoneIconPainter extends CustomPainter {
  _SmartphoneIconPainter({
    required this.color,
    required this.buzzX,
    required this.buzzRotationDeg,
    required this.dotScale,
    required this.activeProgress,
  });

  final Color color;
  final double buzzX;
  final double buzzRotationDeg;
  final double dotScale;
  final double activeProgress;

  static final RRect _bodyRect = RRect.fromLTRBR(
    5,
    2,
    19,
    22,
    const Radius.circular(2),
  );

  static final RRect _screenRect = RRect.fromLTRBR(
    6.5,
    3.5,
    17.5,
    15.5,
    const Radius.circular(1.0),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final scaleFactor = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.scale(scaleFactor, scaleFactor);

    // 1. 스마트폰 바디 그룹 (origin: 12, 12)
    canvas.save();
    canvas.translate(12 + buzzX, 12);
    canvas.rotate(buzzRotationDeg * math.pi / 180.0);
    canvas.translate(-12, -12);

    // 활성화(화면 켜짐 유지 ON) 시 내부 화면 글로우 + 밝기(빛) 심볼 표시
    if (activeProgress > 0) {
      final screenGlowPaint = Paint()
        ..color = color.withValues(alpha: color.a * 0.16 * activeProgress)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(_screenRect, screenGlowPaint);

      final emblemAlpha = color.a * activeProgress;
      final emblemColor = color.withValues(alpha: emblemAlpha);
      final dotCenterPaint = Paint()
        ..color = emblemColor
        ..style = PaintingStyle.fill;
      final rayPaint = Paint()
        ..color = emblemColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;

      canvas.save();
      canvas.translate(12, 9.5);
      canvas.scale(activeProgress, activeProgress);
      canvas.translate(-12, -9.5);
      canvas.drawCircle(const Offset(12, 9.5), 1.5, dotCenterPaint);
      canvas.drawLine(const Offset(12, 6.2), const Offset(12, 7.0), rayPaint);
      canvas.drawLine(const Offset(12, 12.0), const Offset(12, 12.8), rayPaint);
      canvas.drawLine(const Offset(8.7, 9.5), const Offset(9.5, 9.5), rayPaint);
      canvas.drawLine(
        const Offset(14.5, 9.5),
        const Offset(15.3, 9.5),
        rayPaint,
      );
      canvas.restore();
    }

    canvas.drawRRect(_bodyRect, paint);

    // 2. 하단 홈 도트 (origin: 12, 18)
    canvas.save();
    canvas.translate(12, 18);
    canvas.scale(dotScale, dotScale);
    canvas.translate(-12, -18);
    canvas.drawLine(const Offset(12, 18), const Offset(12.01, 18), paint);
    canvas.restore();

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SmartphoneIconPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.buzzX != buzzX ||
        oldDelegate.buzzRotationDeg != buzzRotationDeg ||
        oldDelegate.dotScale != dotScale ||
        oldDelegate.activeProgress != activeProgress;
  }
}
