import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import 'animated_icon_controller.dart';

typedef BoltIconController = AnimatedIconController;

/// Lucide Bolt SVG 패스 + 너트 회전/코어 스케일 + 활성화 시 채움 디자인 전환 컴포넌트
class BoltIcon extends StatefulWidget {
  const BoltIcon({
    super.key,
    this.size = 20,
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
  final BoltIconController? controller;

  @override
  State<BoltIcon> createState() => _BoltIconState();
}

class _BoltIconState extends State<BoltIcon> with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _activeController;
  late final Animation<double> _nutRotation;
  late final Animation<double> _coreScale;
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

    // nutVariants: rotate [0, 30, 0], duration 0.8s, easeInOut
    _nutRotation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 30.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 30.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_controller);

    // coreVariants: scale [1, 0.85, 1], duration 0.8s, easeInOut
    _coreScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.85)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.85, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_controller);

    widget.controller?.attach(_start);
    _repaintListenable = Listenable.merge([_controller, _activeController]);
  }

  late final Listenable _repaintListenable;

  @override
  void didUpdateWidget(covariant BoltIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detach(_start);
      widget.controller?.attach(_start);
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
          painter: _BoltIconPainter(
            color: effectiveColor,
            nutRotationDeg: _nutRotation.value,
            coreScale: _coreScale.value,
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

class _BoltIconPainter extends CustomPainter {
  _BoltIconPainter({
    required this.color,
    required this.nutRotationDeg,
    required this.coreScale,
    required this.activeProgress,
  });

  final Color color;
  final double nutRotationDeg;
  final double coreScale;
  final double activeProgress;

  static final Path _nutPath = _buildNutPath();

  static Path _buildNutPath() {
    const r = Radius.circular(2);
    final path = Path()
      ..moveTo(21, 16)
      ..lineTo(21, 8)
      ..relativeArcToPoint(
        const Offset(-1, -1.73),
        radius: r,
        clockwise: false,
      )
      ..relativeLineTo(-7, -4)
      ..relativeArcToPoint(const Offset(-2, 0), radius: r, clockwise: false)
      ..relativeLineTo(-7, 4)
      ..arcToPoint(const Offset(3, 8), radius: r, clockwise: false)
      ..relativeLineTo(0, 8)
      ..relativeArcToPoint(
        const Offset(1, 1.73),
        radius: r,
        clockwise: false,
      )
      ..relativeLineTo(7, 4)
      ..relativeArcToPoint(const Offset(2, 0), radius: r, clockwise: false)
      ..relativeLineTo(7, -4)
      ..arcToPoint(const Offset(21, 16), radius: r, clockwise: false)
      ..close();
    return path;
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

    canvas.save();
    canvas.scale(scaleFactor, scaleFactor);

    // 활성화 시 외곽 너트는 채우고 중앙 구멍은 evenOdd로 비워둠
    if (activeProgress > 0) {
      final Path nutShape;
      if (nutRotationDeg == 0.0) {
        nutShape = _nutPath;
      } else {
        final nutMatrix = Matrix4.identity()
          ..translateByDouble(12.0, 12.0, 0.0, 1.0)
          ..rotateZ(nutRotationDeg * math.pi / 180.0)
          ..translateByDouble(-12.0, -12.0, 0.0, 1.0);
        nutShape = _nutPath.transform(nutMatrix.storage);
      }

      final compound = Path()
        ..fillType = PathFillType.evenOdd
        ..addPath(nutShape, Offset.zero)
        ..addOval(
          Rect.fromCircle(
            center: const Offset(12, 12),
            radius: 4.0 * coreScale,
          ),
        );

      final fillPaint = Paint()
        ..color = color.withValues(alpha: color.a * activeProgress)
        ..style = PaintingStyle.fill;
      canvas.drawPath(compound, fillPaint);
    }

    // 1. 육각 너트 외곽선 (중심 12, 12 기준 회전)
    canvas.save();
    canvas.translate(12, 12);
    canvas.rotate(nutRotationDeg * math.pi / 180.0);
    canvas.translate(-12, -12);
    canvas.drawPath(_nutPath, paint);
    canvas.restore();

    // 2. 중앙 코어 원 (r=4, 중심 12, 12 기준 스케일)
    canvas.save();
    canvas.translate(12, 12);
    canvas.scale(coreScale, coreScale);
    canvas.translate(-12, -12);
    canvas.drawCircle(const Offset(12, 12), 4, paint);
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BoltIconPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.nutRotationDeg != nutRotationDeg ||
        oldDelegate.coreScale != coreScale ||
        oldDelegate.activeProgress != activeProgress;
  }
}
