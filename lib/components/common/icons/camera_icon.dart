import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';

/// Lucide `camera` SVG 패스 기반 아이콘 컴포넌트
class CameraIcon extends StatelessWidget {
  const CameraIcon({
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
        painter: _CameraPainter(
          color: effectiveColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _CameraPainter extends CustomPainter {
  const _CameraPainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  static final Path _bodyPath = Path()
    ..moveTo(13.997, 4)
    ..arcToPoint(
      const Offset(15.757, 5.05),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(16.243, 5.95)
    ..arcToPoint(
      const Offset(18.003, 7),
      radius: const Radius.circular(2),
      clockwise: false,
    )
    ..lineTo(20, 7)
    ..arcToPoint(
      const Offset(22, 9),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(22, 18)
    ..arcToPoint(
      const Offset(20, 20),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(4, 20)
    ..arcToPoint(
      const Offset(2, 18),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(2, 9)
    ..arcToPoint(
      const Offset(4, 7),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(5.997, 7)
    ..arcToPoint(
      const Offset(7.756, 5.952),
      radius: const Radius.circular(2),
      clockwise: false,
    )
    ..lineTo(8.245, 5.048)
    ..arcToPoint(
      const Offset(10.004, 4),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..close();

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
    canvas.drawCircle(const Offset(12, 13), 3, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CameraPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
