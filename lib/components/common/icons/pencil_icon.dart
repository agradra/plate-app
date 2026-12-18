import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';
import 'animated_icon_controller.dart';

typedef PencilIconController = AnimatedIconController;

/// Lucide Pencil SVG 패스 + 필기 흔들림 애니메이션 컴포넌트
class PencilIcon extends StatefulWidget {
  const PencilIcon({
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
  final PencilIconController? controller;

  @override
  State<PencilIcon> createState() => _PencilIconState();
}

class _PencilIconState extends State<PencilIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _rotation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (700 * widget.durationScale).round()),
    );

    // writeVariants: rotate [0, -4.5, 4, -2, 0], duration 0.7s, easeInOut
    _rotation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -4.5)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -4.5, end: 4.0)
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
    ]).animate(_controller);

    widget.controller?.attach(_start, _stop);
  }

  @override
  void didUpdateWidget(covariant PencilIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detach(_start);
      widget.controller?.attach(_start, _stop);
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
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        widget.color ?? IconTheme.of(context).color ?? AppColors.textPrimary;

    final iconWidget = AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          size: Size.square(widget.size),
          painter: _PencilIconPainter(
            color: effectiveColor,
            rotationDeg: _rotation.value,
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

class _PencilIconPainter extends CustomPainter {
  _PencilIconPainter({
    required this.color,
    required this.rotationDeg,
  });

  final Color color;
  final double rotationDeg;

  static final Path _pencilPath = _buildPencilPath();

  static Path _buildPencilPath() {
    final path = Path()
      // M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z
      ..moveTo(21.174, 6.812)
      ..relativeArcToPoint(
        const Offset(-3.986, -3.987),
        radius: const Radius.circular(1),
        clockwise: false,
      )
      ..lineTo(3.842, 16.174)
      ..relativeArcToPoint(
        const Offset(-0.5, 0.83),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..relativeLineTo(-1.321, 4.352)
      ..relativeArcToPoint(
        const Offset(0.623, 0.622),
        radius: const Radius.circular(0.5),
        clockwise: false,
      )
      ..relativeLineTo(4.353, -1.32)
      ..relativeArcToPoint(
        const Offset(0.83, -0.497),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..close()
      // m15 5 4 4
      ..moveTo(15, 5)
      ..relativeLineTo(4, 4);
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

    // origin: (3, 21) 연필 끝 기준 회전
    canvas.translate(3, 21);
    canvas.rotate(rotationDeg * math.pi / 180.0);
    canvas.translate(-3, -21);
    canvas.drawPath(_pencilPath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PencilIconPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.rotationDeg != rotationDeg;
  }
}
