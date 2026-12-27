import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';
import 'animated_icon_controller.dart';

typedef CalendarIconController = AnimatedIconController;

/// Lucide `calendar-days` SVG 패스 + 상단 링 바운스 & 날짜 점 순차 펄스 애니메이션 컴포넌트
class CalendarIcon extends StatefulWidget {
  const CalendarIcon({
    super.key,
    this.size = 20.0,
    this.color,
    this.strokeWidth = 2.0,
    this.durationScale = 1.0,
    this.isAnimated = true,
    this.animateOnHover = false,
    this.controller,
  });

  final double size;
  final Color? color;
  final double strokeWidth;
  final double durationScale;
  final bool isAnimated;
  final bool animateOnHover;
  final CalendarIconController? controller;

  @override
  State<CalendarIcon> createState() => _CalendarIconState();
}

class _CalendarIconState extends State<CalendarIcon>
    with SingleTickerProviderStateMixin {
  static const int _totalDurationMs = 900;

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: (_totalDurationMs * widget.durationScale).round(),
      ),
    );
    widget.controller?.attach(_start);
  }

  @override
  void didUpdateWidget(covariant CalendarIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.durationScale != widget.durationScale) {
      _controller.duration = Duration(
        milliseconds: (_totalDurationMs * widget.durationScale).round(),
      );
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detach(_start);
      widget.controller?.attach(_start);
    }
  }

  void _start() {
    if (!widget.isAnimated || !mounted) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    _controller.forward(from: 0.0);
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
    final paintWidget = SizedBox.square(
      dimension: widget.size,
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _CalendarIconPainter(
          progress: _controller,
          color: effectiveColor,
          strokeWidth: widget.strokeWidth,
        ),
      ),
    );

    if (!widget.animateOnHover) return paintWidget;
    return MouseRegion(
      onEnter: (_) => _start(),
      child: paintWidget,
    );
  }
}

class _CalendarIconPainter extends CustomPainter {
  _CalendarIconPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;
  final double strokeWidth;

  static const List<Offset> _dayCenters = [
    Offset(8, 13),
    Offset(12, 13),
    Offset(16, 13),
    Offset(8, 17),
    Offset(12, 17),
    Offset(16, 17),
  ];

  // 상단 링 y: [0, 1.6, -0.3, 0], times: [0, 0.4, 0.75, 1], duration: 0.6s / 0.9s
  static double _computeRingOffsetY(double ms) {
    const ringDurationMs = 600.0;
    if (ms <= 0.0 || ms >= ringDurationMs) return 0.0;
    final t = ms / ringDurationMs;
    if (t < 0.4) {
      final k = Curves.easeInOut.transform(t / 0.4);
      return 1.6 * k;
    } else if (t < 0.75) {
      final k = Curves.easeInOut.transform((t - 0.4) / 0.35);
      return 1.6 + (-0.3 - 1.6) * k;
    } else {
      final k = Curves.easeInOut.transform((t - 0.75) / 0.25);
      return -0.3 * (1.0 - k);
    }
  }

  // 날짜 점 scale: [1, 1.7, 1], duration: 0.45s, delay: 0.1s + i * 0.07s
  static double _computeDayScale(double ms, int index) {
    final startMs = 100.0 + index * 70.0;
    const durMs = 450.0;
    if (ms <= startMs || ms >= startMs + durMs) return 1.0;
    final t = (ms - startMs) / durMs;
    if (t < 0.5) {
      final k = Curves.easeInOut.transform(t / 0.5);
      return 1.0 + 0.7 * k;
    } else {
      final k = Curves.easeInOut.transform((t - 0.5) / 0.5);
      return 1.7 - 0.7 * k;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    final ms = progress.value * 900.0;

    canvas.save();
    canvas.scale(scale);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // rect x="3" y="3" width="18" height="18" rx="2"
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 3, 18, 18),
        const Radius.circular(2),
      ),
      strokePaint,
    );

    // M3 9h18
    canvas.drawLine(const Offset(3, 9), const Offset(21, 9), strokePaint);

    // M8 2v3 / M16 2v3 (ring bounce)
    final ringY = _computeRingOffsetY(ms);
    canvas.drawLine(Offset(8, 2 + ringY), Offset(8, 5 + ringY), strokePaint);
    canvas.drawLine(Offset(16, 2 + ringY), Offset(16, 5 + ringY), strokePaint);

    // 날짜 점 6개 (각 중심 기준 scale 1 -> 1.7 -> 1)
    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final baseRadius = strokeWidth / 2;
    for (var i = 0; i < _dayCenters.length; i++) {
      final dotScale = _computeDayScale(ms, i);
      canvas.drawCircle(_dayCenters[i], baseRadius * dotScale, dotPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CalendarIconPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.progress != progress;
  }
}
