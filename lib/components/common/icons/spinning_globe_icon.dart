import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';

/// Lucide `globe` 스타일로 경도선이 구면 투영을 따라 자전하는 웹 검색 아이콘
class SpinningGlobeIcon extends StatefulWidget {
  const SpinningGlobeIcon({
    super.key,
    this.size = 24.0,
    this.color,
    this.strokeWidth = 2.0,
    this.duration = const Duration(milliseconds: 2200),
  });

  final double size;
  final Color? color;
  final double strokeWidth;
  final Duration duration;

  @override
  State<SpinningGlobeIcon> createState() => _SpinningGlobeIconState();
}

class _SpinningGlobeIconState extends State<SpinningGlobeIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      if (_controller.isAnimating) _controller.stop();
      _controller.value = 0.0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant SpinningGlobeIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        widget.color ?? IconTheme.of(context).color ?? AppColors.textPrimary;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return SizedBox.square(
            dimension: widget.size,
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: _SpinningGlobePainter(
                phase: _controller.value,
                color: effectiveColor,
                strokeWidth: widget.strokeWidth,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SpinningGlobePainter extends CustomPainter {
  const _SpinningGlobePainter({
    required this.phase,
    required this.color,
    required this.strokeWidth,
  });

  final double phase;
  final Color color;
  final double strokeWidth;

  static const double _radius = 10.0;
  static const Offset _center = Offset(12.0, 12.0);
  static const int _meridianCount = 3;
  static final Path _clipPath = Path()
    ..addOval(Rect.fromCircle(center: _center, radius: _radius));

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.scale(scale, scale);

    // 1. 외곽 원 + 적도선
    canvas.drawCircle(_center, _radius, paint);
    canvas.drawLine(const Offset(2.0, 12.0), const Offset(22.0, 12.0), paint);

    // 2. 원 내부로 클립 후 3개의 경도선이 왼쪽 -> 오른쪽으로 구면 자전
    canvas.save();
    canvas.clipPath(_clipPath);

    for (var i = 0; i < _meridianCount; i++) {
      // u ∈ [0, 1) -> theta ∈ [-pi/2, +pi/2)
      final u = (phase + i / _meridianCount) % 1.0;
      final theta = (u - 0.5) * math.pi;
      final sinT = math.sin(theta);
      final rx = _radius * sinT.abs();

      // 가장자리에 가까울수록 살짝 부드럽게 페이드해 입체 자전감 강화
      final edgeFade = math.cos(theta).clamp(0.25, 1.0);
      final meridianPaint = Paint()
        ..color = color.withValues(alpha: color.a * edgeFade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      if (rx < 0.35) {
        canvas.drawLine(
          const Offset(12.0, 2.0),
          const Offset(12.0, 22.0),
          meridianPaint,
        );
      } else {
        final rect = Rect.fromCenter(
          center: _center,
          width: rx * 2.0,
          height: _radius * 2.0,
        );
        // 왼쪽 반구(theta < 0): pi/2 -> 3pi/2, 오른쪽 반구(theta > 0): -pi/2 -> pi/2
        final startAngle = sinT >= 0 ? -math.pi / 2 : math.pi / 2;
        canvas.drawArc(rect, startAngle, math.pi, false, meridianPaint);
      }
    }

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SpinningGlobePainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
