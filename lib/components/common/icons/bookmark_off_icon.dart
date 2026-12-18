import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';

/// Lucide `bookmark-off` SVG 패스 기반 아이콘 컴포넌트
class BookmarkOffIcon extends StatelessWidget {
  const BookmarkOffIcon({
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
        painter: _BookmarkOffPainter(
          color: effectiveColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _BookmarkOffPainter extends CustomPainter {
  const _BookmarkOffPainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  static final Path _bodyPath = Path()
    ..moveTo(19, 19)
    ..lineTo(19, 20)
    ..arcToPoint(
      const Offset(17.504, 20.868),
      radius: const Radius.circular(1),
      clockwise: true,
    )
    ..lineTo(12.992, 18.29)
    ..arcToPoint(
      const Offset(11.008, 18.29),
      radius: const Radius.circular(2),
      clockwise: false,
    )
    ..lineTo(6.496, 20.868)
    ..arcToPoint(
      const Offset(5, 20),
      radius: const Radius.circular(1),
      clockwise: true,
    )
    ..lineTo(5, 5);

  static final Path _topRightPath = Path()
    ..moveTo(8.656, 3)
    ..lineTo(17, 3)
    ..arcToPoint(
      const Offset(19, 5),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(19, 13.344);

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

    canvas.drawPath(_bodyPath, paint);

    // m2 2 20 20
    canvas.drawLine(
      const Offset(2, 2),
      const Offset(22, 22),
      paint,
    );

    canvas.drawPath(_topRightPath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BookmarkOffPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
