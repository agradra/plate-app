import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';
import 'animated_icon_controller.dart';

typedef SparklesIconController = AnimatedIconController;

/// Lucide Sparkles SVG 패스 + 메인 스파클 점프/채움 & 작은 별 깜빡임 애니메이션 컴포넌트
class SparklesIcon extends StatefulWidget {
  const SparklesIcon({
    super.key,
    this.size = 18,
    this.color,
    this.durationScale = 1.0,
    this.isAnimated = true,
    this.animateOnHover = true,
    this.controller,
  });

  final double size;
  final Color? color;
  final double durationScale;
  final bool isAnimated;
  final bool animateOnHover;
  final SparklesIconController? controller;

  @override
  State<SparklesIcon> createState() => _SparklesIconState();
}

class _SparklesIconState extends State<SparklesIcon>
    with TickerProviderStateMixin {
  late final AnimationController _sparkleController;
  late final AnimationController _starController;

  late final Animation<double> _sparkleOffsetY;
  late final Animation<double> _sparkleFillOpacity;
  late final Animation<double> _starOpacity;

  Timer? _starDelayTimer;

  @override
  void initState() {
    super.initState();

    _sparkleController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (1000 * widget.durationScale).round()),
    );
    _starController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (1400 * widget.durationScale).round()),
    );

    // SPARKLE_VARIANTS: y [0, -1, 0, 0] + 부드러운 fill 펄스(0 -> 1 -> 0)
    _sparkleOffsetY = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: ConstantTween(0.0),
        weight: 1,
      ),
    ]).animate(_sparkleController);

    _sparkleFillOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: ConstantTween(1.0),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 35,
      ),
    ]).animate(_sparkleController);

    // STAR_VARIANTS: opacity [1, 0, 1, 0, 1]
    _starOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 1),
    ]).animate(_starController);

    widget.controller?.attach(_start, _stop);
    _repaintListenable = Listenable.merge([_sparkleController, _starController]);
  }

  late final Listenable _repaintListenable;

  @override
  void didUpdateWidget(covariant SparklesIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detach(_start);
      widget.controller?.attach(_start, _stop);
    }
  }

  void _start() {
    if (!widget.isAnimated) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;

    _starDelayTimer?.cancel();
    _starController.reset();
    _sparkleController.forward(from: 0);
    _starDelayTimer = Timer(
      Duration(milliseconds: (180 * widget.durationScale).round()),
      () {
        if (!mounted) return;
        _starController.forward(from: 0);
      },
    );
  }

  void _stop() {
    _starDelayTimer?.cancel();
    _sparkleController.reset();
    _starController.reset();
  }

  @override
  void dispose() {
    _starDelayTimer?.cancel();
    widget.controller?.detach(_start);
    _sparkleController.dispose();
    _starController.dispose();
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
          painter: _SparklesIconPainter(
            color: effectiveColor,
            sparkleOffsetY: _sparkleOffsetY.value,
            sparkleFillOpacity: _sparkleFillOpacity.value,
            starOpacity: _starController.isAnimating ? _starOpacity.value : 1.0,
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

class _SparklesIconPainter extends CustomPainter {
  _SparklesIconPainter({
    required this.color,
    required this.sparkleOffsetY,
    required this.sparkleFillOpacity,
    required this.starOpacity,
  });

  final Color color;
  final double sparkleOffsetY;
  final double sparkleFillOpacity;
  final double starOpacity;

  static final Path _sparklePath = _buildSparklePath();
  static final Path _starsPath = _buildStarsPath();

  static Path _buildSparklePath() {
    return Path()
      // M9.937 15.5A2 2 0 0 0 8.5 14.063l-6.135-1.582a.5.5 0 0 1 0-.962L8.5 9.936A2 2 0 0 0 9.937 8.5l1.582-6.135a.5.5 0 0 1 .963 0L14.063 8.5A2 2 0 0 0 15.5 9.937l6.135 1.581a.5.5 0 0 1 0 .964L15.5 14.063a2 2 0 0 0-1.437 1.437l-1.582 6.135a.5.5 0 0 1-.963 0z
      ..moveTo(9.937, 15.5)
      ..arcToPoint(
        const Offset(8.5, 14.063),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..relativeLineTo(-6.135, -1.582)
      ..relativeArcToPoint(
        const Offset(0, -0.962),
        radius: const Radius.circular(0.5),
        clockwise: true,
      )
      ..lineTo(8.5, 9.936)
      ..arcToPoint(
        const Offset(9.937, 8.5),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..relativeLineTo(1.582, -6.135)
      ..relativeArcToPoint(
        const Offset(0.963, 0),
        radius: const Radius.circular(0.5),
        clockwise: true,
      )
      ..lineTo(14.063, 8.5)
      ..arcToPoint(
        const Offset(15.5, 9.937),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..relativeLineTo(6.135, 1.581)
      ..relativeArcToPoint(
        const Offset(0, 0.964),
        radius: const Radius.circular(0.5),
        clockwise: true,
      )
      ..lineTo(15.5, 14.063)
      ..relativeArcToPoint(
        const Offset(-1.437, 1.437),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..relativeLineTo(-1.582, 6.135)
      ..relativeArcToPoint(
        const Offset(-0.963, 0),
        radius: const Radius.circular(0.5),
        clockwise: true,
      )
      ..close();
  }

  static Path _buildStarsPath() {
    return Path()
      // M20 3v4, M22 5h-4
      ..moveTo(20, 3)
      ..lineTo(20, 7)
      ..moveTo(22, 5)
      ..lineTo(18, 5)
      // M4 17v2, M5 18H3
      ..moveTo(4, 17)
      ..lineTo(4, 19)
      ..moveTo(5, 18)
      ..lineTo(3, 18);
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

    // 1. 메인 스파클
    canvas.save();
    canvas.translate(0, sparkleOffsetY);
    if (sparkleFillOpacity > 0) {
      final fillPaint = Paint()
        ..color = color.withValues(alpha: color.a * sparkleFillOpacity)
        ..style = PaintingStyle.fill;
      canvas.drawPath(_sparklePath, fillPaint);
    }
    canvas.drawPath(_sparklePath, strokePaint);
    canvas.restore();

    // 2. 작은 십자 별들
    if (starOpacity > 0) {
      final starPaint = Paint()
        ..color = color.withValues(alpha: color.a * starOpacity.clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(_starsPath, starPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SparklesIconPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.sparkleOffsetY != sparkleOffsetY ||
        oldDelegate.sparkleFillOpacity != sparkleFillOpacity ||
        oldDelegate.starOpacity != starOpacity;
  }
}
