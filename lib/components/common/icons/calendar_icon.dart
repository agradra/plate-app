import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';

/// Lucide `calendar` SVG 패스 기반 아이콘 컴포넌트
class CalendarIcon extends StatelessWidget {
  const CalendarIcon({
    super.key,
    this.size = 20.0,
    this.color,
    this.strokeWidth = 2.0,
  });

  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        color ?? IconTheme.of(context).color ?? AppColors.textPrimary;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: _CalendarIconPainter(
          color: effectiveColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _CalendarIconPainter extends CustomPainter {
  const _CalendarIconPainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // M8 2v4 / M16 2v4
    canvas.drawLine(const Offset(8, 2), const Offset(8, 6), paint);
    canvas.drawLine(const Offset(16, 2), const Offset(16, 6), paint);

    // rect width="18" height="18" x="3" y="4" rx="2"
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 4, 18, 18),
        const Radius.circular(2),
      ),
      paint,
    );

    // M3 10h18
    canvas.drawLine(const Offset(3, 10), const Offset(21, 10), paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CalendarIconPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
