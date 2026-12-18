import 'package:material_ui/material_ui.dart';
import '../../theme/app_colors.dart';

/// `plate-title-logo.svg` 기반 앱 타이틀 로고 벡터 컴포넌트 (viewBox: 38 x 11)
class PlateTitleLogo extends StatelessWidget {
  const PlateTitleLogo({
    super.key,
    this.height = 22.0,
    this.width,
    this.color,
  });

  static const double viewBoxWidth = 38.0;
  static const double viewBoxHeight = 11.0;
  static const double aspectRatio = viewBoxWidth / viewBoxHeight;

  final double height;
  final double? width;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolvedWidth = width ?? height * aspectRatio;
    final resolvedColor = color ?? AppColors.textPrimary;

    return Semantics(
      label: 'PLATE',
      image: true,
      child: SizedBox(
        width: resolvedWidth,
        height: height,
        child: CustomPaint(
          painter: _PlateTitleLogoPainter(color: resolvedColor),
        ),
      ),
    );
  }
}

class _PlateTitleLogoPainter extends CustomPainter {
  const _PlateTitleLogoPainter({required this.color});

  final Color color;

  static final List<Path> _paths = _buildPaths();

  static List<Path> _buildPaths() {
    // P
    final pPath = Path()
      ..moveTo(3.64624e-08, 1.00027)
      ..cubicTo(3.64624e-08, 1.00027, -4.76837e-07, 0.000272775, 1, 0.000272426)
      ..cubicTo(2, 0.000272077, 1.5, 0.000183439, 4, 9.17196e-05)
      ..cubicTo(6.5, 0, 7, 2.00018, 7, 3.00009)
      ..cubicTo(7, 4, 6.5, 6, 4, 6.00009)
      ..cubicTo(4, 5.21904, 4, 4.00009, 4, 4.00009)
      ..cubicTo(4, 4.00009, 5, 4.00009, 5, 3.00009)
      ..cubicTo(5, 2.00009, 4, 2.00009, 4, 2.00009)
      ..lineTo(3, 2.00009)
      ..cubicTo(3, 2.00009, 2, 2.00009, 2, 3.00009)
      ..cubicTo(2, 4.00009, 3, 4.00009, 3, 4.00009)
      ..lineTo(4, 4.00009)
      ..cubicTo(4, 4.00009, 4, 5.21904, 4, 6.00009)
      ..cubicTo(3.60948, 6.00009, 3, 6.00009, 3, 6.00009)
      ..cubicTo(3, 6.00009, 2, 6.00027, 2, 7.00027)
      ..cubicTo(2, 8.00027, 2, 8.00027, 2, 9.00027)
      ..cubicTo(2, 10.0003, 1, 10.0003, 1, 10.0003)
      ..cubicTo(1, 10.0003, -0.000220496, 10.0003, 3.64624e-08, 9.00027)
      ..cubicTo(0.000220569, 8.00027, 3.64624e-08, 1.00027, 3.64624e-08, 1.00027)
      ..close();

    // L
    final lPath = Path()
      ..moveTo(8, 1)
      ..cubicTo(8, 1, 8, 0, 9, 0)
      ..cubicTo(10, 0, 10, 1, 10, 1)
      ..cubicTo(10, 1, 10, 6, 10, 7)
      ..cubicTo(10, 8, 11, 8, 11, 8)
      ..lineTo(13, 8)
      ..cubicTo(13, 8, 14, 8, 14, 9)
      ..cubicTo(14, 10, 13, 10, 13, 10)
      ..lineTo(9, 10)
      ..cubicTo(9, 10, 7.99916, 10, 8, 9.1)
      ..cubicTo(8.00084, 8.2, 8, 1, 8, 1)
      ..close();

    // A
    final aPath = Path()
      ..moveTo(15, 3)
      ..cubicTo(15, 0, 18, 0, 18, 0)
      ..lineTo(18.5, 0.000148684)
      ..lineTo(18.5, 2.00015)
      ..lineTo(18, 2.00015)
      ..cubicTo(18, 2.00015, 17, 2.00015, 17, 3.00015)
      ..cubicTo(17, 4.00015, 18, 4.00015, 18, 4.00015)
      ..lineTo(19, 4.00015)
      ..cubicTo(19, 4.00015, 20, 4.00015, 20, 3.00015)
      ..cubicTo(20, 2.00015, 19, 2.00015, 19, 2.00015)
      ..lineTo(18.5, 2.00015)
      ..lineTo(18.5, 0.000148684)
      ..lineTo(19, 0.000148684)
      ..cubicTo(19, 0.000148684, 22, 0, 22, 3.00015)
      ..cubicTo(22, 6.0003, 22, 9.00015, 22, 9.00015)
      ..cubicTo(22, 9.00015, 22, 10.0001, 21, 10.0001)
      ..cubicTo(20, 10.0001, 20, 9.00015, 20, 9.00015)
      ..cubicTo(20, 9.00015, 20, 8.00015, 20, 7.00015)
      ..cubicTo(20, 6.00015, 19, 6.00015, 19, 6.00015)
      ..lineTo(18, 6.00015)
      ..cubicTo(18, 6.00015, 17, 6.00015, 17, 7.00015)
      ..cubicTo(17, 8.00015, 17, 9.00015, 17, 9.00015)
      ..cubicTo(17, 9.00015, 17, 10.0001, 16, 10.0001)
      ..cubicTo(15, 10.0001, 15, 9.00015, 15, 9.00015)
      ..cubicTo(15, 9.00015, 15, 6, 15, 3)
      ..close();

    // T
    final tPath = Path()
      ..moveTo(24, 0)
      ..lineTo(30, 0)
      ..cubicTo(30, 0, 31, 0, 31, 1)
      ..cubicTo(31, 2, 30, 2, 30, 2)
      ..lineTo(29, 2)
      ..cubicTo(29, 2, 28, 2, 28, 3)
      ..cubicTo(28, 4, 28, 9, 28, 9)
      ..cubicTo(28, 9, 28, 10, 27, 10)
      ..cubicTo(26, 10, 26, 9, 26, 9)
      ..cubicTo(26, 9, 26, 4, 26, 3)
      ..cubicTo(26, 2, 25, 2, 25, 2)
      ..lineTo(24, 2)
      ..cubicTo(24, 2, 23, 2, 23, 1)
      ..cubicTo(23, 0, 24, 0, 24, 0)
      ..close();

    // E
    final ePath = Path()
      ..moveTo(32, 1)
      ..cubicTo(32, -2.38419e-07, 33, 0, 33, 0)
      ..lineTo(37, 0)
      ..cubicTo(37, 0, 38, -1.19209e-07, 38, 1)
      ..cubicTo(38, 2, 37, 2, 37, 2)
      ..lineTo(35, 2)
      ..cubicTo(35, 2, 34, 2, 34, 3)
      ..cubicTo(34, 4, 35, 4, 35, 4)
      ..lineTo(37, 4)
      ..cubicTo(37, 4, 38, 4, 38, 5)
      ..cubicTo(38, 6, 37, 6, 37, 6)
      ..lineTo(35, 6)
      ..cubicTo(35, 6, 34, 6, 34, 7)
      ..cubicTo(34, 8, 35, 8, 35, 8)
      ..lineTo(37, 8)
      ..cubicTo(37, 8, 38, 8, 38, 9)
      ..cubicTo(38, 10, 37, 10, 37, 10)
      ..lineTo(33, 10)
      ..cubicTo(33, 10, 32, 10.2, 32, 9.1)
      ..cubicTo(32, 8, 32, 2, 32, 1)
      ..close();

    return [pPath, lPath, aPath, tPath, ePath];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.save();
    canvas.scale(
      size.width / PlateTitleLogo.viewBoxWidth,
      size.height / PlateTitleLogo.viewBoxHeight,
    );
    for (final path in _paths) {
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PlateTitleLogoPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
