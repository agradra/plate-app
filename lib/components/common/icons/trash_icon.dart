import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';

class TrashIcon extends StatelessWidget {
  final double size;
  final Color? color;
  final double strokeWidth;

  const TrashIcon({
    super.key,
    this.size = 24.0,
    this.color,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        color ?? IconTheme.of(context).color ?? AppColors.textPrimary;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: _TrashIconPainter(
          color: effectiveColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _TrashIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _TrashIconPainter({
    required this.color,
    required this.strokeWidth,
  });

  static final Path _bodyPath = Path()
    ..moveTo(19, 6)
    ..lineTo(19, 20)
    ..arcToPoint(
      const Offset(17, 22),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(7, 22)
    ..arcToPoint(
      const Offset(5, 20),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(5, 6);

  static final Path _handlePath = Path()
    ..moveTo(8, 6)
    ..lineTo(8, 4)
    ..arcToPoint(
      const Offset(10, 2),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(14, 2)
    ..arcToPoint(
      const Offset(16, 4),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(16, 6);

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

    canvas.drawLine(const Offset(10, 11), const Offset(10, 17), paint);
    canvas.drawLine(const Offset(14, 11), const Offset(14, 17), paint);
    canvas.drawPath(_bodyPath, paint);
    canvas.drawLine(const Offset(3, 6), const Offset(21, 6), paint);
    canvas.drawPath(_handlePath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TrashIconPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
