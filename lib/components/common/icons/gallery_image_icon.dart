import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';

/// Lucide `image` SVG 패스 기반 아이콘 컴포넌트
class GalleryImageIcon extends StatelessWidget {
  const GalleryImageIcon({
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
        painter: _GalleryImagePainter(
          color: effectiveColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _GalleryImagePainter extends CustomPainter {
  const _GalleryImagePainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  static final Path _mountainPath = Path()
    ..moveTo(21, 15)
    ..lineTo(17.914, 11.914)
    ..arcToPoint(
      const Offset(15.086, 11.914),
      radius: const Radius.circular(2),
      clockwise: false,
    )
    ..lineTo(6, 21);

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

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 3, 18, 18),
        const Radius.circular(2),
      ),
      paint,
    );

    canvas.drawCircle(const Offset(9, 9), 2, paint);
    canvas.drawPath(_mountainPath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GalleryImagePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
