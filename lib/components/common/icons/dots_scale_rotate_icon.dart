import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';

/// 12개의 점이 파도치듯 커졌다 작아지며 전체가 반시계 방향으로 회전하는 로딩 아이콘
/// (`svg-spinners:12-dots-scale-rotate` 사양 정밀 구현)
class DotsScaleRotateIcon extends StatefulWidget {
  const DotsScaleRotateIcon({
    super.key,
    this.size = 24.0,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  State<DotsScaleRotateIcon> createState() => _DotsScaleRotateIconState();
}

class _DotsScaleRotateIconState extends State<DotsScaleRotateIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // 6.0초 전체 회전 주기 = 1.2초 파동 주기 × 5 (끊김 없는 연속 루프)
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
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
              painter: _DotsScaleRotatePainter(
                progress: _controller.value,
                color: effectiveColor,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DotsScaleRotatePainter extends CustomPainter {
  const _DotsScaleRotatePainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  static const Curve _growCurve = Cubic(0.27, 0.42, 0.37, 0.99);
  static const Curve _shrinkCurve = Cubic(0.53, 0.0, 0.61, 0.73);

  // 시계방향 0.1초 시차 순서의 12개 점 좌표 (viewBox 24x24)
  static const List<Offset> _dotCenters = [
    Offset(12.0, 3.0),
    Offset(16.5, 4.21),
    Offset(19.79, 7.5),
    Offset(21.0, 12.0),
    Offset(19.79, 16.5),
    Offset(16.5, 19.79),
    Offset(12.0, 21.0),
    Offset(7.5, 19.79),
    Offset(4.21, 16.5),
    Offset(3.0, 12.0),
    Offset(4.21, 7.5),
    Offset(7.5, 4.21),
  ];

  static double _dotRadiusAt(double cycleTimeSec, int index) {
    // 1.2초 파동 주기에서 index * 0.1초 시차로 0.6초 동안 1 -> 2 -> 1 보간
    final elapsed = (cycleTimeSec - index * 0.1) % 1.2;
    final local = elapsed < 0 ? elapsed + 1.2 : elapsed;
    if (local >= 0.6) return 1.0;
    if (local < 0.3) {
      return 1.0 + _growCurve.transform(local / 0.3);
    }
    return 2.0 - _shrinkCurve.transform((local - 0.3) / 0.3);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    final timeSec = progress * 6.0;
    final cycleTimeSec = timeSec % 1.2;
    // values="360 12 12;0 12 12" -> 반시계 방향 회전
    final rotationRad = (1.0 - progress) * math.pi * 2.0;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.save();
    canvas.scale(scale, scale);
    canvas.translate(12.0, 12.0);
    canvas.rotate(rotationRad);
    canvas.translate(-12.0, -12.0);

    for (var i = 0; i < _dotCenters.length; i++) {
      final radius = _dotRadiusAt(cycleTimeSec, i);
      canvas.drawCircle(_dotCenters[i], radius, paint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DotsScaleRotatePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
