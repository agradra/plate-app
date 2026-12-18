import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';
import 'animated_icon_controller.dart';

typedef BookmarkIconController = AnimatedIconController;

/// Lucide Bookmark SVG 패스 + 수직 점프/스쿼시&스트레치 애니메이션 컴포넌트
class BookmarkIcon extends StatefulWidget {
  const BookmarkIcon({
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
  final BookmarkIconController? controller;

  @override
  State<BookmarkIcon> createState() => _BookmarkIconState();
}

class _BookmarkIconState extends State<BookmarkIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _offsetY;
  late final Animation<double> _scaleY;
  late final Animation<double> _scaleX;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (550 * widget.durationScale).round()),
    );

    // bookmarkVariants: y [0, -4, 0], duration 0.55s, easeOut
    _offsetY = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -4.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -4.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 1,
      ),
    ]).animate(_controller);

    // scaleY: [1, 1.1, 0.95, 1]
    _scaleY = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.1)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.1, end: 0.95)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.95, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 1,
      ),
    ]).animate(_controller);

    // scaleX: [1, 0.97, 1.02, 1]
    _scaleX = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.97)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.97, end: 1.02)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.02, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 1,
      ),
    ]).animate(_controller);

    widget.controller?.attach(_start, _stop);
  }

  @override
  void didUpdateWidget(covariant BookmarkIcon oldWidget) {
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
          painter: _BookmarkIconPainter(
            color: effectiveColor,
            offsetY: _offsetY.value,
            scaleX: _scaleX.value,
            scaleY: _scaleY.value,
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

class _BookmarkIconPainter extends CustomPainter {
  _BookmarkIconPainter({
    required this.color,
    required this.offsetY,
    required this.scaleX,
    required this.scaleY,
  });

  final Color color;
  final double offsetY;
  final double scaleX;
  final double scaleY;

  static final Path _bookmarkPath = _buildBookmarkPath();

  static Path _buildBookmarkPath() {
    // M17 3a2 2 0 0 1 2 2v15a1 1 0 0 1-1.496.868l-4.512-2.578a2 2 0 0 0-1.984 0l-4.512 2.578A1 1 0 0 1 5 20V5a2 2 0 0 1 2-2z
    return Path()
      ..moveTo(17, 3)
      ..relativeArcToPoint(
        const Offset(2, 2),
        radius: const Radius.circular(2),
        clockwise: true,
      )
      ..relativeLineTo(0, 15)
      ..relativeArcToPoint(
        const Offset(-1.496, 0.868),
        radius: const Radius.circular(1),
        clockwise: true,
      )
      ..relativeLineTo(-4.512, -2.578)
      ..relativeArcToPoint(
        const Offset(-1.984, 0),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..relativeLineTo(-4.512, 2.578)
      ..arcToPoint(
        const Offset(5, 20),
        radius: const Radius.circular(1),
        clockwise: true,
      )
      ..lineTo(5, 5)
      ..relativeArcToPoint(
        const Offset(2, -2),
        radius: const Radius.circular(2),
        clockwise: true,
      )
      ..close();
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
    canvas.translate(12, 12 + offsetY);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-12, -12);
    canvas.drawPath(_bookmarkPath, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BookmarkIconPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.offsetY != offsetY ||
        oldDelegate.scaleX != scaleX ||
        oldDelegate.scaleY != scaleY;
  }
}
