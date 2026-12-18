import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';
import 'animated_icon_controller.dart';

typedef FolderPlusCornerIconController = AnimatedIconController;

/// Lucide FolderPlusCorner SVG 패스 + 우측 하단 `+` 회전 애니메이션 컴포넌트
class FolderPlusCornerIcon extends StatefulWidget {
  const FolderPlusCornerIcon({
    super.key,
    this.size = 20.0,
    this.color,
    this.strokeWidth = 2.0,
    this.durationScale = 1.0,
    this.isAnimated = true,
    this.animateOnHover = true,
    this.controller,
  });

  final double size;
  final Color? color;
  final double strokeWidth;
  final double durationScale;
  final bool isAnimated;
  final bool animateOnHover;
  final FolderPlusCornerIconController? controller;

  @override
  State<FolderPlusCornerIcon> createState() => _FolderPlusCornerIconState();
}

class _FolderPlusCornerIconState extends State<FolderPlusCornerIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _plusRotationRad;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (480 * widget.durationScale).round()),
    );

    // 90도 회전 시 `+` 대칭 구조상 시작과 끝 모양이 자연스럽게 일치
    _plusRotationRad = Tween<double>(begin: 0.0, end: math.pi / 2)
        .chain(CurveTween(curve: Curves.easeOutBack))
        .animate(_controller);

    widget.controller?.attach(_start, _stop);
  }

  @override
  void didUpdateWidget(covariant FolderPlusCornerIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detach(_start);
      widget.controller?.attach(_start, _stop);
    }
  }

  void _start() {
    if (!widget.isAnimated) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    _controller.forward(from: 0);
  }

  void _stop() {
    _controller.reset();
  }

  @override
  void dispose() {
    widget.controller?.detach(_start);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        widget.color ?? IconTheme.of(context).color ?? AppColors.textPrimary;

    final iconWidget = AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          size: Size.square(widget.size),
          painter: _FolderPlusCornerIconPainter(
            color: effectiveColor,
            strokeWidth: widget.strokeWidth,
            plusRotationRad: _plusRotationRad.value,
          ),
        );
      },
    );

    if (!widget.animateOnHover) return iconWidget;

    return MouseRegion(
      onEnter: (_) => _start(),
      child: iconWidget,
    );
  }
}

class _FolderPlusCornerIconPainter extends CustomPainter {
  _FolderPlusCornerIconPainter({
    required this.color,
    required this.strokeWidth,
    required this.plusRotationRad,
  });

  final Color color;
  final double strokeWidth;
  final double plusRotationRad;

  static final Path _folderPath = _buildFolderPath();
  static final Path _plusPath = _buildPlusPath();

  static Path _buildFolderPath() {
    return Path()
      // M22 11.354V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2h9.354
      ..moveTo(22, 11.354)
      ..lineTo(22, 8)
      ..relativeArcToPoint(
        const Offset(-2, -2),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..relativeLineTo(-7.9, 0)
      ..relativeArcToPoint(
        const Offset(-1.69, -0.9),
        radius: const Radius.circular(2),
        clockwise: true,
      )
      ..lineTo(9.6, 3.9)
      ..arcToPoint(
        const Offset(7.93, 3),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..lineTo(4, 3)
      ..relativeArcToPoint(
        const Offset(-2, 2),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..relativeLineTo(0, 13)
      ..relativeArcToPoint(
        const Offset(2, 2),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..relativeLineTo(9.354, 0);
  }

  static Path _buildPlusPath() {
    return Path()
      // M16 17h6
      ..moveTo(16, 17)
      ..relativeLineTo(6, 0)
      // M19 14v6
      ..moveTo(19, 14)
      ..relativeLineTo(0, 6);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scaleFactor = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.scale(scaleFactor, scaleFactor);

    canvas.drawPath(_folderPath, paint);

    // 우측 하단 + 기호 중심 (19, 17) 기준 회전
    canvas.translate(19, 17);
    canvas.rotate(plusRotationRad);
    canvas.translate(-19, -17);
    canvas.drawPath(_plusPath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FolderPlusCornerIconPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.plusRotationRad != plusRotationRad;
  }
}
