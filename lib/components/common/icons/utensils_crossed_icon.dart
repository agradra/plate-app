import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';

/// Lucide `utensils-crossed` SVG 패스 기반 아이콘 컴포넌트
class UtensilsCrossedIcon extends StatelessWidget {
  const UtensilsCrossedIcon({
    super.key,
    this.size = 24.0,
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
        painter: _UtensilsCrossedPainter(
          color: effectiveColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _UtensilsCrossedPainter extends CustomPainter {
  const _UtensilsCrossedPainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  static final Path _forkHeadPath = Path()
    ..moveTo(16, 2)
    ..lineTo(13.7, 4.3)
    ..arcToPoint(
      const Offset(13.7, 8.5),
      radius: const Radius.circular(3),
      clockwise: false,
    )
    ..lineTo(15.5, 10.3)
    ..arcToPoint(
      const Offset(19.7, 10.3),
      radius: const Radius.circular(3),
      clockwise: false,
    )
    ..lineTo(22, 8);

  static final Path _knifePath = Path()
    ..moveTo(15, 15)
    ..lineTo(3.3, 3.3)
    ..arcToPoint(
      const Offset(3.3, 9.3),
      radius: const Radius.circular(4.2),
      clockwise: false,
    )
    ..lineTo(10.6, 16.6)
    ..cubicTo(11.3, 17.3, 12.6, 17.3, 13.4, 16.6)
    ..close()
    ..moveTo(15, 15)
    ..lineTo(22, 22);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(_forkHeadPath, paint);
    canvas.drawPath(_knifePath, paint);
    canvas.drawLine(
      const Offset(2.1, 21.8),
      const Offset(8.5, 15.5),
      paint,
    );
    canvas.drawLine(
      const Offset(19, 5),
      const Offset(12, 12),
      paint,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _UtensilsCrossedPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
