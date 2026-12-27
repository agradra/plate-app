import 'package:material_ui/material_ui.dart';

import '../../../theme/app_motion.dart';
import 'slashable_lucide_icon.dart';

/// Lucide `zap` SVG 패스 기반 플래시 아이콘 컴포넌트
class ZapIcon extends StatelessWidget {
  const ZapIcon({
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

  static final Path _zapPath = Path()
    ..moveTo(15.914, 4.0)
    ..arcToPoint(
      const Offset(13.44, 2.439),
      radius: const Radius.circular(1.5),
      clockwise: false,
    )
    ..lineTo(4.44, 11.439)
    ..arcToPoint(
      const Offset(5.5, 14.0),
      radius: const Radius.circular(1.5),
      clockwise: false,
    )
    ..lineTo(9.502, 14.0)
    ..arcToPoint(
      const Offset(9.973, 14.666),
      radius: const Radius.circular(0.5),
      clockwise: true,
    )
    ..lineTo(8.086, 20.0)
    ..arcToPoint(
      const Offset(10.561, 21.56),
      radius: const Radius.circular(1.5),
      clockwise: false,
    )
    ..lineTo(19.561, 12.56)
    ..arcToPoint(
      const Offset(18.5, 10.0),
      radius: const Radius.circular(1.5),
      clockwise: false,
    )
    ..lineTo(14.503, 10.0)
    ..arcToPoint(
      const Offset(14.031, 9.333),
      radius: const Radius.circular(0.5),
      clockwise: true,
    )
    ..close();

  static void _drawGlyph(Canvas canvas, Paint paint) {
    canvas.drawPath(_zapPath, paint);
  }

  @override
  Widget build(BuildContext context) {
    return SlashableLucideIcon(
      size: size,
      color: color,
      strokeWidth: strokeWidth,
      isOff: isOff,
      duration: duration,
      slashStart: const Offset(3.0, 3.0),
      slashEnd: const Offset(21.0, 21.0),
      drawBaseGlyph: _drawGlyph,
    );
  }
}
