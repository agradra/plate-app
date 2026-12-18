import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import 'animated_icon_controller.dart';

typedef DumbbellIconController = AnimatedIconController;

/// Lucide Dumbbell SVG 패스 + 2회 리프트(회전+스케일) + 활성화 시 플레이트 채움 컴포넌트
class DumbbellIcon extends StatefulWidget {
  const DumbbellIcon({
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
  final DumbbellIconController? controller;

  @override
  State<DumbbellIcon> createState() => _DumbbellIconState();
}

class _DumbbellIconState extends State<DumbbellIcon>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _activeController;
  late final Animation<double> _rotation;
  late final Animation<double> _scale;
  late final CurvedAnimation _activeCurve;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (800 * widget.durationScale).round()),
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

    // liftVariants: rotate [0, -16, 0, -16, 0], times [0, 0.25, 0.5, 0.75, 1]
    _rotation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -16.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -16.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -16.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -16.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
    ]).animate(_controller);

    // liftVariants: scale [1, 0.92, 1, 0.92, 1]
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.92)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.92, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.92)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.92, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
    ]).animate(_controller);

    widget.controller?.attach(_start, _stop);
    _repaintListenable = Listenable.merge([_controller, _activeController]);
  }

  late final Listenable _repaintListenable;

  @override
  void didUpdateWidget(covariant DumbbellIcon oldWidget) {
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
          painter: _DumbbellIconPainter(
            color: effectiveColor,
            rotationDeg: _rotation.value,
            scale: _scale.value,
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

class _DumbbellIconPainter extends CustomPainter {
  _DumbbellIconPainter({
    required this.color,
    required this.rotationDeg,
    required this.scale,
    required this.activeProgress,
  });

  final Color color;
  final double rotationDeg;
  final double scale;
  final double activeProgress;

  static final Path _platesPath = _buildPlatesPath();
  static final Path _barsPath = _buildBarsPath();

  static Path _buildPlatesPath() {
    const r = Radius.circular(2);
    return Path()
      // 우상단 플레이트: M17.596 12.768a2 2 0 1 0 2.829-2.829l-1.768-1.767a2 2 0 0 0 2.828-2.829l-2.828-2.828a2 2 0 0 0-2.829 2.828l-1.767-1.768a2 2 0 1 0-2.829 2.829z
      ..moveTo(17.596, 12.768)
      ..relativeArcToPoint(
        const Offset(2.829, -2.829),
        radius: r,
        largeArc: true,
        clockwise: false,
      )
      ..relativeLineTo(-1.768, -1.767)
      ..relativeArcToPoint(
        const Offset(2.828, -2.829),
        radius: r,
        largeArc: false,
        clockwise: false,
      )
      ..relativeLineTo(-2.828, -2.828)
      ..relativeArcToPoint(
        const Offset(-2.829, 2.828),
        radius: r,
        largeArc: false,
        clockwise: false,
      )
      ..relativeLineTo(-1.767, -1.768)
      ..relativeArcToPoint(
        const Offset(-2.829, 2.829),
        radius: r,
        largeArc: true,
        clockwise: false,
      )
      ..close()
      // 좌하단 플레이트: M5.343 21.485a2 2 0 1 0 2.829-2.828l1.767 1.768a2 2 0 1 0 2.829-2.829l-6.364-6.364a2 2 0 1 0-2.829 2.829l1.768 1.767a2 2 0 0 0-2.828 2.829z
      ..moveTo(5.343, 21.485)
      ..relativeArcToPoint(
        const Offset(2.829, -2.828),
        radius: r,
        largeArc: true,
        clockwise: false,
      )
      ..relativeLineTo(1.767, 1.768)
      ..relativeArcToPoint(
        const Offset(2.829, -2.829),
        radius: r,
        largeArc: true,
        clockwise: false,
      )
      ..relativeLineTo(-6.364, -6.364)
      ..relativeArcToPoint(
        const Offset(-2.829, 2.829),
        radius: r,
        largeArc: true,
        clockwise: false,
      )
      ..relativeLineTo(1.768, 1.767)
      ..relativeArcToPoint(
        const Offset(-2.828, 2.829),
        radius: r,
        largeArc: false,
        clockwise: false,
      )
      ..close();
  }

  static Path _buildBarsPath() {
    return Path()
      // m2.5 21.5 1.4-1.4
      ..moveTo(2.5, 21.5)
      ..relativeLineTo(1.4, -1.4)
      // m20.1 3.9 1.4-1.4
      ..moveTo(20.1, 3.9)
      ..relativeLineTo(1.4, -1.4)
      // m9.6 14.4 4.8-4.8
      ..moveTo(9.6, 14.4)
      ..relativeLineTo(4.8, -4.8);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scaleFactor = size.width / 24.0;
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.scale(scaleFactor, scaleFactor);
    canvas.translate(12, 12);
    canvas.rotate(rotationDeg * math.pi / 180.0);
    canvas.scale(scale, scale);
    canvas.translate(-12, -12);

    if (activeProgress > 0) {
      final fillPaint = Paint()
        ..color = color.withValues(alpha: color.a * activeProgress)
        ..style = PaintingStyle.fill;
      canvas.drawPath(_platesPath, fillPaint);
    }

    canvas.drawPath(_platesPath, strokePaint);
    canvas.drawPath(_barsPath, strokePaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DumbbellIconPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.rotationDeg != rotationDeg ||
        oldDelegate.scale != scale ||
        oldDelegate.activeProgress != activeProgress;
  }
}
