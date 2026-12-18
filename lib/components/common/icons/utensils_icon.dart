import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import 'animated_icon_controller.dart';

typedef UtensilsIconController = AnimatedIconController;

/// Lucide Utensils SVG 패스 + 포크/나이프 교차 흔들림 + 활성화 시 채움 디자인 전환 컴포넌트
class UtensilsIcon extends StatefulWidget {
  const UtensilsIcon({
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
  final UtensilsIconController? controller;

  @override
  State<UtensilsIcon> createState() => _UtensilsIconState();
}

class _UtensilsIconState extends State<UtensilsIcon>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _activeController;
  late final Animation<double> _forkRotation;
  late final Animation<double> _knifeRotation;
  late final CurvedAnimation _activeCurve;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (600 * widget.durationScale).round()),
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

    // forkVariants: rotate [0, 7, -2, 0], times [0, 0.4, 0.75, 1]
    _forkRotation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 7.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 7.0, end: -2.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -2.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
    ]).animate(_controller);

    // knifeVariants: rotate [0, -7, 2, 0], times [0, 0.4, 0.75, 1]
    _knifeRotation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -7.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -7.0, end: 2.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 2.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
    ]).animate(_controller);

    widget.controller?.attach(_start, _stop);
    _repaintListenable = Listenable.merge([_controller, _activeController]);
  }

  late final Listenable _repaintListenable;

  @override
  void didUpdateWidget(covariant UtensilsIcon oldWidget) {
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
    _controller.forward(from: 0);
  }

  void _stop() {
    _controller.reset();
  }

  @override
  void dispose() {
    widget.controller?.detach(_start);
    _activeCurve.dispose();
    _controller.dispose();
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
          painter: _UtensilsIconPainter(
            color: effectiveColor,
            forkRotationDeg: _forkRotation.value,
            knifeRotationDeg: _knifeRotation.value,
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

class _UtensilsIconPainter extends CustomPainter {
  _UtensilsIconPainter({
    required this.color,
    required this.forkRotationDeg,
    required this.knifeRotationDeg,
    required this.activeProgress,
  });

  final Color color;
  final double forkRotationDeg;
  final double knifeRotationDeg;
  final double activeProgress;

  static final Path _forkPath = _buildForkPath();
  static final Path _forkFillPath = _buildForkFillPath();
  static final Path _knifePath = _buildKnifePath();
  static final Path _knifeBladeFillPath = _buildKnifeBladeFillPath();

  static Path _buildForkPath() {
    final path = Path()
      // M3 2v7c0 1.1.9 2 2 2h4a2 2 0 0 0 2-2V2
      ..moveTo(3, 2)
      ..relativeLineTo(0, 7)
      ..relativeCubicTo(0, 1.1, 0.9, 2, 2, 2)
      ..relativeLineTo(4, 0)
      ..relativeArcToPoint(
        const Offset(2, -2),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..lineTo(11, 2)
      // M7 2v20
      ..moveTo(7, 2)
      ..relativeLineTo(0, 20);
    return path;
  }

  static Path _buildForkFillPath() {
    // 상단 갈래(prongs)가 선명히 보이도록 하단 보울 영역만 채움
    return Path()
      ..moveTo(3, 6.5)
      ..lineTo(3, 9)
      ..relativeCubicTo(0, 1.1, 0.9, 2, 2, 2)
      ..lineTo(9, 11)
      ..arcToPoint(
        const Offset(11, 9),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..lineTo(11, 6.5)
      ..close();
  }

  static Path _buildKnifeBladeFillPath() {
    return Path()
      ..moveTo(21, 15)
      ..lineTo(21, 2)
      ..relativeArcToPoint(
        const Offset(-5, 5),
        radius: const Radius.circular(5),
        clockwise: false,
      )
      ..relativeLineTo(0, 6)
      ..relativeCubicTo(0, 1.1, 0.9, 2, 2, 2)
      ..relativeLineTo(3, 0)
      ..close();
  }

  static Path _buildKnifePath() {
    return Path.from(_knifeBladeFillPath)
      ..moveTo(21, 15)
      ..relativeLineTo(0, 7);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scaleFactor = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = activeProgress > 0
        ? (Paint()
          ..color = color.withValues(alpha: color.a * activeProgress)
          ..style = PaintingStyle.fill)
        : null;

    canvas.save();
    canvas.scale(scaleFactor, scaleFactor);

    // 1. 포크 (origin: 7, 22)
    canvas.save();
    canvas.translate(7, 22);
    canvas.rotate(forkRotationDeg * math.pi / 180.0);
    canvas.translate(-7, -22);
    if (fillPaint != null) {
      canvas.drawPath(_forkFillPath, fillPaint);
    }
    canvas.drawPath(_forkPath, paint);
    canvas.restore();

    // 2. 나이프 (origin: 18.5, 22)
    canvas.save();
    canvas.translate(18.5, 22);
    canvas.rotate(knifeRotationDeg * math.pi / 180.0);
    canvas.translate(-18.5, -22);
    if (fillPaint != null) {
      canvas.drawPath(_knifeBladeFillPath, fillPaint);
    }
    canvas.drawPath(_knifePath, paint);
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _UtensilsIconPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.forkRotationDeg != forkRotationDeg ||
        oldDelegate.knifeRotationDeg != knifeRotationDeg ||
        oldDelegate.activeProgress != activeProgress;
  }
}
