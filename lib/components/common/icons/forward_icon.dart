import 'package:material_ui/material_ui.dart';
import '../../../theme/app_colors.dart';

/// Lucide `forward` SVG 패스 기반 아이콘 컴포넌트
class ForwardIcon extends StatelessWidget {
  const ForwardIcon({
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
        painter: _ForwardPainter(
          color: effectiveColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _ForwardPainter extends CustomPainter {
  const _ForwardPainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  static final Path _arrowHeadPath = Path()
    ..moveTo(15, 17)
    ..lineTo(20, 12)
    ..lineTo(15, 7);

  static final Path _stemPath = Path()
    ..moveTo(4, 18)
    ..lineTo(4, 16)
    ..arcToPoint(
      const Offset(8, 12),
      radius: const Radius.circular(4),
      clockwise: true,
    )
    ..lineTo(20, 12);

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

    canvas.drawPath(_arrowHeadPath, paint);
    canvas.drawPath(_stemPath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ForwardPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
