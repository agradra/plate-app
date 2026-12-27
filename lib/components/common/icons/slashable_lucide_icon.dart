import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';

/// 대각선 사선(cutout 포함) 애니메이션을 공통 제공하는 Lucide 24×24 아이콘 기반 위젯
/// - 사선이 그려질 때(`slashProgress > 0.001`)만 `canvas.saveLayer`를 사용해 평상시 GPU 오버헤드 제거
class SlashableLucideIcon extends StatefulWidget {
  const SlashableLucideIcon({
    super.key,
    required this.size,
    required this.color,
    required this.strokeWidth,
    required this.isOff,
    required this.duration,
    required this.slashStart,
    required this.slashEnd,
    required this.drawBaseGlyph,
  });

  final double size;
  final Color? color;
  final double strokeWidth;
  final bool isOff;
  final Duration duration;
  final Offset slashStart;
  final Offset slashEnd;
  final void Function(Canvas canvas, Paint paint) drawBaseGlyph;

  @override
  State<SlashableLucideIcon> createState() => _SlashableLucideIconState();
}

class _SlashableLucideIconState extends State<SlashableLucideIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curve;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.isOff ? 1.0 : 0.0,
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.standardCurve,
    );
  }

  @override
  void didUpdateWidget(covariant SlashableLucideIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.isOff != widget.isOff) {
      final disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (disableAnimations) {
        _controller.value = widget.isOff ? 1.0 : 0.0;
      } else if (widget.isOff) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        widget.color ?? IconTheme.of(context).color ?? AppColors.textPrimary;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: effectiveColor),
      duration: disableAnimations ? Duration.zero : widget.duration,
      curve: AppMotion.standardCurve,
      builder: (context, animatedColor, _) {
        final resolvedColor = animatedColor ?? effectiveColor;
        return AnimatedBuilder(
          animation: _curve,
          builder: (context, _) {
            return SizedBox.square(
              dimension: widget.size,
              child: CustomPaint(
                size: Size.square(widget.size),
                painter: _SlashableLucidePainter(
                  color: resolvedColor,
                  strokeWidth: widget.strokeWidth,
                  slashProgress: _curve.value,
                  slashStart: widget.slashStart,
                  slashEnd: widget.slashEnd,
                  drawBaseGlyph: widget.drawBaseGlyph,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SlashableLucidePainter extends CustomPainter {
  const _SlashableLucidePainter({
    required this.color,
    required this.strokeWidth,
    required this.slashProgress,
    required this.slashStart,
    required this.slashEnd,
    required this.drawBaseGlyph,
  });

  final Color color;
  final double strokeWidth;
  final double slashProgress;
  final Offset slashStart;
  final Offset slashEnd;
  final void Function(Canvas canvas, Paint paint) drawBaseGlyph;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    final needsCutoutLayer = slashProgress > 0.001;
    if (needsCutoutLayer) {
      canvas.saveLayer(Offset.zero & size, Paint());
    } else {
      canvas.save();
    }
    canvas.scale(scale, scale);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    drawBaseGlyph(canvas, paint);

    if (needsCutoutLayer) {
      final end = Offset.lerp(slashStart, slashEnd, slashProgress)!;
      final cutoutPaint = Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 2.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(slashStart, end, cutoutPaint);
      canvas.drawLine(slashStart, end, paint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SlashableLucidePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.slashProgress != slashProgress ||
        oldDelegate.slashStart != slashStart ||
        oldDelegate.slashEnd != slashEnd ||
        oldDelegate.drawBaseGlyph != drawBaseGlyph;
  }
}
