import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';

/// 설정 등 정적 UI에서 사용하는 Lucide 24×24 스트로크 아이콘 목록
enum LucideIconType {
  utensils,
  layoutGrid,
  flame,
  pieChart,
  slidersHorizontal,
  clock,
  sparkles,
  database,
  scrollText,
  rotateCcw,
  info,
  chevronRight,
  chevronDown,
  externalLink,
  upload,
  download,
  trash2,
}

/// 공식 Lucide SVG 패스를 24×24 viewBox 기준으로 그리는 경량 정적 아이콘 위젯
class LucideIcon extends StatelessWidget {
  const LucideIcon({
    super.key,
    required this.icon,
    this.size = 18,
    this.color,
    this.strokeWidth = 2.0,
  });

  final LucideIconType icon;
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
        painter: _LucideIconPainter(
          icon: icon,
          color: effectiveColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _LucideIconPainter extends CustomPainter {
  const _LucideIconPainter({
    required this.icon,
    required this.color,
    required this.strokeWidth,
  });

  final LucideIconType icon;
  final Color color;
  final double strokeWidth;

  static final Path _utensilsPath = Path()
    // M3 2v7c0 1.1.9 2 2 2h4a2 2 0 0 0 2-2V2
    ..moveTo(3, 2)
    ..relativeLineTo(0, 7)
    ..relativeCubicTo(0, 1.1, 0.9, 2, 2, 2)
    ..relativeLineTo(4, 0)
    ..relativeArcToPoint(
      const Offset(2, -2),
      radius: const Radius.circular(2),
      clockwise: false,
    )
    ..lineTo(11, 2)
    // M7 2v20
    ..moveTo(7, 2)
    ..relativeLineTo(0, 20)
    // M21 15V2a5 5 0 0 0-5 5v6c0 1.1.9 2 2 2h3Zm0 0v7
    ..moveTo(21, 15)
    ..lineTo(21, 2)
    ..relativeArcToPoint(
      const Offset(-5, 5),
      radius: const Radius.circular(5),
      clockwise: false,
    )
    ..relativeLineTo(0, 6)
    ..relativeCubicTo(0, 1.1, 0.9, 2, 2, 2)
    ..relativeLineTo(3, 0)
    ..close()
    ..moveTo(21, 15)
    ..relativeLineTo(0, 7);

  static final Path _layoutGridPath = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 3, 7, 7),
        const Radius.circular(1),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14, 3, 7, 7),
        const Radius.circular(1),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14, 14, 7, 7),
        const Radius.circular(1),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 14, 7, 7),
        const Radius.circular(1),
      ),
    );

  static final Path _flamePath = Path()
    // M8.5 14.5A2.5 2.5 0 0 0 11 12c0-1.38-.5-2-1-3-1.072-2.143-.224-4.054 2-6
    // .5 2.5 2 4.9 4 6.5 2 1.6 3 3.5 3 5.5a7 7 0 1 1-14 0c0-1.153.433-2.294 1-3a2.5 2.5 0 0 0 2.5 2.5z
    ..moveTo(8.5, 14.5)
    ..arcToPoint(
      const Offset(11, 12),
      radius: const Radius.circular(2.5),
      clockwise: false,
    )
    ..relativeCubicTo(0, -1.38, -0.5, -2, -1, -3)
    ..relativeCubicTo(-1.072, -2.143, -0.224, -4.054, 2, -6)
    ..relativeCubicTo(0.5, 2.5, 2, 4.9, 4, 6.5)
    ..relativeCubicTo(2, 1.6, 3, 3.5, 3, 5.5)
    ..relativeArcToPoint(
      const Offset(-14, 0),
      radius: const Radius.circular(7),
      largeArc: true,
      clockwise: true,
    )
    ..relativeCubicTo(0, -1.153, 0.433, -2.294, 1, -3)
    ..relativeArcToPoint(
      const Offset(2.5, 2.5),
      radius: const Radius.circular(2.5),
      clockwise: false,
    )
    ..close();

  static final Path _pieChartPath = Path()
    // M21 12c.552 0 1.005-.449.95-.998a10 10 0 0 0-8.953-8.951c-.55-.055-.998.398-.998.95v8a1 1 0 0 0 1 1z
    ..moveTo(21, 12)
    ..relativeCubicTo(0.552, 0, 1.005, -0.449, 0.95, -0.998)
    ..relativeArcToPoint(
      const Offset(-8.953, -8.951),
      radius: const Radius.circular(10),
      clockwise: false,
    )
    ..relativeCubicTo(-0.55, -0.055, -0.998, 0.398, -0.998, 0.95)
    ..relativeLineTo(0, 8)
    ..relativeArcToPoint(
      const Offset(1, 1),
      radius: const Radius.circular(1),
      clockwise: false,
    )
    ..close()
    // M21.21 15.89A10 10 0 1 1 8 2.83
    ..moveTo(21.21, 15.89)
    ..arcToPoint(
      const Offset(8, 2.83),
      radius: const Radius.circular(10),
      largeArc: true,
      clockwise: true,
    );

  static final Path _slidersHorizontalPath = Path()
    ..moveTo(21, 4)
    ..lineTo(14, 4)
    ..moveTo(10, 4)
    ..lineTo(3, 4)
    ..moveTo(14, 2)
    ..lineTo(14, 6)
    ..moveTo(21, 12)
    ..lineTo(12, 12)
    ..moveTo(8, 12)
    ..lineTo(3, 12)
    ..moveTo(8, 10)
    ..lineTo(8, 14)
    ..moveTo(21, 20)
    ..lineTo(16, 20)
    ..moveTo(12, 20)
    ..lineTo(3, 20)
    ..moveTo(16, 18)
    ..lineTo(16, 22);

  static final Path _clockPath = Path()
    ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 10))
    ..moveTo(12, 6)
    ..lineTo(12, 12)
    ..lineTo(16, 14);

  static final Path _sparklesPath = Path()
    // M9.937 15.5A2 2 0 0 0 8.5 14.063l-6.135-1.582a.5.5 0 0 1 0-.962L8.5 9.936A2 2 0 0 0 9.937 8.5l1.582-6.135a.5.5 0 0 1 .963 0L14.063 8.5A2 2 0 0 0 15.5 9.937l6.135 1.581a.5.5 0 0 1 0 .964L15.5 14.063a2 2 0 0 0-1.437 1.437l-1.582 6.135a.5.5 0 0 1-.963 0z
    ..moveTo(9.937, 15.5)
    ..arcToPoint(
      const Offset(8.5, 14.063),
      radius: const Radius.circular(2),
      clockwise: false,
    )
    ..relativeLineTo(-6.135, -1.582)
    ..relativeArcToPoint(
      const Offset(0, -0.962),
      radius: const Radius.circular(0.5),
      clockwise: true,
    )
    ..lineTo(8.5, 9.936)
    ..arcToPoint(
      const Offset(9.937, 8.5),
      radius: const Radius.circular(2),
      clockwise: false,
    )
    ..relativeLineTo(1.582, -6.135)
    ..relativeArcToPoint(
      const Offset(0.963, 0),
      radius: const Radius.circular(0.5),
      clockwise: true,
    )
    ..lineTo(14.063, 8.5)
    ..arcToPoint(
      const Offset(15.5, 9.937),
      radius: const Radius.circular(2),
      clockwise: false,
    )
    ..relativeLineTo(6.135, 1.581)
    ..relativeArcToPoint(
      const Offset(0, 0.964),
      radius: const Radius.circular(0.5),
      clockwise: true,
    )
    ..lineTo(15.5, 14.063)
    ..relativeArcToPoint(
      const Offset(-1.437, 1.437),
      radius: const Radius.circular(2),
      clockwise: false,
    )
    ..relativeLineTo(-1.582, 6.135)
    ..relativeArcToPoint(
      const Offset(-0.963, 0),
      radius: const Radius.circular(0.5),
      clockwise: true,
    )
    ..close()
    // M20 3v4, M22 5h-4
    ..moveTo(20, 3)
    ..lineTo(20, 7)
    ..moveTo(22, 5)
    ..lineTo(18, 5)
    // M4 17v2, M5 18H3
    ..moveTo(4, 17)
    ..lineTo(4, 19)
    ..moveTo(5, 18)
    ..lineTo(3, 18);

  static final Path _databasePath = Path()
    ..addOval(
      Rect.fromCenter(center: const Offset(12, 5), width: 18, height: 6),
    )
    // M3 5V19A9 3 0 0 0 21 19V5
    ..moveTo(3, 5)
    ..lineTo(3, 19)
    ..arcToPoint(
      const Offset(21, 19),
      radius: const Radius.elliptical(9, 3),
      clockwise: false,
    )
    ..lineTo(21, 5)
    // M3 12A9 3 0 0 0 21 12
    ..moveTo(3, 12)
    ..arcToPoint(
      const Offset(21, 12),
      radius: const Radius.elliptical(9, 3),
      clockwise: false,
    );

  static final Path _scrollTextPath = Path()
    // M15 12h-5
    ..moveTo(15, 12)
    ..relativeLineTo(-5, 0)
    // M15 8h-5
    ..moveTo(15, 8)
    ..relativeLineTo(-5, 0)
    // M19 17V5a2 2 0 0 0-2-2H4
    ..moveTo(19, 17)
    ..lineTo(19, 5)
    ..relativeArcToPoint(
      const Offset(-2, -2),
      radius: const Radius.circular(2),
      clockwise: false,
    )
    ..lineTo(4, 3)
    // M8 21h12a2 2 0 0 0 2-2v-1a1 1 0 0 0-1-1H11a1 1 0 0 0-1 1v1a2 2 0 1 1-4 0V5a2 2 0 1 0-4 0v2a1 1 0 0 0 1 1h3
    ..moveTo(8, 21)
    ..relativeLineTo(12, 0)
    ..relativeArcToPoint(
      const Offset(2, -2),
      radius: const Radius.circular(2),
      clockwise: false,
    )
    ..relativeLineTo(0, -1)
    ..relativeArcToPoint(
      const Offset(-1, -1),
      radius: const Radius.circular(1),
      clockwise: false,
    )
    ..lineTo(11, 17)
    ..relativeArcToPoint(
      const Offset(-1, 1),
      radius: const Radius.circular(1),
      clockwise: false,
    )
    ..relativeLineTo(0, 1)
    ..relativeArcToPoint(
      const Offset(-4, 0),
      radius: const Radius.circular(2),
      largeArc: true,
      clockwise: true,
    )
    ..lineTo(6, 5)
    ..relativeArcToPoint(
      const Offset(-4, 0),
      radius: const Radius.circular(2),
      largeArc: true,
      clockwise: false,
    )
    ..relativeLineTo(0, 2)
    ..relativeArcToPoint(
      const Offset(1, 1),
      radius: const Radius.circular(1),
      clockwise: false,
    )
    ..relativeLineTo(3, 0);

  static final Path _rotateCcwPath = Path()
    // M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8
    ..moveTo(3, 12)
    ..relativeArcToPoint(
      const Offset(9, -9),
      radius: const Radius.circular(9),
      largeArc: true,
      clockwise: false,
    )
    ..relativeArcToPoint(
      const Offset(-6.74, 2.74),
      radius: const Radius.circular(9.75),
      clockwise: false,
    )
    ..lineTo(3, 8)
    // M3 3v5h5
    ..moveTo(3, 3)
    ..relativeLineTo(0, 5)
    ..relativeLineTo(5, 0);

  static final Path _infoPath = Path()
    ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 10))
    ..moveTo(12, 16)
    ..lineTo(12, 12)
    ..moveTo(12, 8)
    ..lineTo(12.01, 8);

  static final Path _chevronRightPath = Path()
    ..moveTo(9, 18)
    ..lineTo(15, 12)
    ..lineTo(9, 6);

  static final Path _chevronDownPath = Path()
    ..moveTo(6, 9)
    ..lineTo(12, 15)
    ..lineTo(18, 9);

  static final Path _externalLinkPath = Path()
    // M15 3h6v6
    ..moveTo(15, 3)
    ..relativeLineTo(6, 0)
    ..relativeLineTo(0, 6)
    // M10 14 21 3
    ..moveTo(10, 14)
    ..lineTo(21, 3)
    // M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6
    ..moveTo(18, 13)
    ..relativeLineTo(0, 6)
    ..relativeArcToPoint(
      const Offset(-2, 2),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(5, 21)
    ..relativeArcToPoint(
      const Offset(-2, -2),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(3, 8)
    ..relativeArcToPoint(
      const Offset(2, -2),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..relativeLineTo(6, 0);

  static final Path _uploadPath = Path()
    // M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4
    ..moveTo(21, 15)
    ..relativeLineTo(0, 4)
    ..relativeArcToPoint(
      const Offset(-2, 2),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(5, 21)
    ..relativeArcToPoint(
      const Offset(-2, -2),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..relativeLineTo(0, -4)
    // m17 8-5-5-5 5
    ..moveTo(17, 8)
    ..lineTo(12, 3)
    ..lineTo(7, 8)
    // M12 3v12
    ..moveTo(12, 3)
    ..relativeLineTo(0, 12);

  static final Path _downloadPath = Path()
    // M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4
    ..moveTo(21, 15)
    ..relativeLineTo(0, 4)
    ..relativeArcToPoint(
      const Offset(-2, 2),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(5, 21)
    ..relativeArcToPoint(
      const Offset(-2, -2),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..relativeLineTo(0, -4)
    // m7 10 5 5 5-5
    ..moveTo(7, 10)
    ..lineTo(12, 15)
    ..lineTo(17, 10)
    // M12 15V3
    ..moveTo(12, 15)
    ..lineTo(12, 3);

  static final Path _trash2Path = Path()
    // M3 6h18
    ..moveTo(3, 6)
    ..relativeLineTo(18, 0)
    // M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6
    ..moveTo(19, 6)
    ..relativeLineTo(0, 14)
    ..relativeCubicTo(0, 1, -1, 2, -2, 2)
    ..lineTo(7, 22)
    ..relativeCubicTo(-1, 0, -2, -1, -2, -2)
    ..lineTo(5, 6)
    // M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2
    ..moveTo(8, 6)
    ..lineTo(8, 4)
    ..relativeCubicTo(0, -1, 1, -2, 2, -2)
    ..relativeLineTo(4, 0)
    ..relativeCubicTo(1, 0, 2, 1, 2, 2)
    ..relativeLineTo(0, 2)
    // M10 11v6, M14 11v6
    ..moveTo(10, 11)
    ..relativeLineTo(0, 6)
    ..moveTo(14, 11)
    ..relativeLineTo(0, 6);

  Path _pathFor(LucideIconType type) {
    return switch (type) {
      LucideIconType.utensils => _utensilsPath,
      LucideIconType.layoutGrid => _layoutGridPath,
      LucideIconType.flame => _flamePath,
      LucideIconType.pieChart => _pieChartPath,
      LucideIconType.slidersHorizontal => _slidersHorizontalPath,
      LucideIconType.clock => _clockPath,
      LucideIconType.sparkles => _sparklesPath,
      LucideIconType.database => _databasePath,
      LucideIconType.scrollText => _scrollTextPath,
      LucideIconType.rotateCcw => _rotateCcwPath,
      LucideIconType.info => _infoPath,
      LucideIconType.chevronRight => _chevronRightPath,
      LucideIconType.chevronDown => _chevronDownPath,
      LucideIconType.externalLink => _externalLinkPath,
      LucideIconType.upload => _uploadPath,
      LucideIconType.download => _downloadPath,
      LucideIconType.trash2 => _trash2Path,
    };
  }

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
    canvas.drawPath(_pathFor(icon), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LucideIconPainter oldDelegate) {
    return oldDelegate.icon != icon ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
