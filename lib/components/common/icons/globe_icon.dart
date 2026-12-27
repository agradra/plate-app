import 'package:material_ui/material_ui.dart';

import '../../../theme/app_motion.dart';
import 'slashable_lucide_icon.dart';

/// Lucide `globe` / `globe-off` SVG 패스 기반 웹 검색 아이콘 컴포넌트
class GlobeIcon extends StatelessWidget {
  const GlobeIcon({
    super.key,
    this.size = 24.0,
    this.color,
    this.strokeWidth = 2.0,
    this.isOff = false,
    this.duration = AppMotion.normal,
  });

  final double size;
  final Color? color;
  final double strokeWidth;
  final bool isOff;
  final Duration duration;

  static final Path _meridianPath = Path()
    ..moveTo(12.0, 2.0)
    ..arcToPoint(
      const Offset(12.0, 22.0),
      radius: const Radius.circular(14.5),
      clockwise: false,
    )
    ..arcToPoint(
      const Offset(12.0, 2.0),
      radius: const Radius.circular(14.5),
      clockwise: false,
    );

  static void _drawGlyph(Canvas canvas, Paint paint) {
    canvas.drawCircle(const Offset(12.0, 12.0), 10.0, paint);
    canvas.drawPath(_meridianPath, paint);
    canvas.drawLine(const Offset(2.0, 12.0), const Offset(22.0, 12.0), paint);
  }

  @override
  Widget build(BuildContext context) {
    return SlashableLucideIcon(
      size: size,
      color: color,
      strokeWidth: strokeWidth,
      isOff: isOff,
      duration: duration,
      slashStart: const Offset(2.0, 2.0),
      slashEnd: const Offset(22.0, 22.0),
      drawBaseGlyph: _drawGlyph,
    );
  }
}
