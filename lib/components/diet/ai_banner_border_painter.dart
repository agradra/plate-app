import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// AI 상단 상태 배너 외곽 보더와 생각 중 흐르는 이너 글로우, 경고/오류 글로우를 그리는 페인터
class AiBannerBorderPainter extends CustomPainter {
  const AiBannerBorderPainter({
    required this.borderRadius,
    required this.phase,
    required this.borderColor,
    required this.glowColor,
    required this.problemGlowColor,
    required this.thinkingOpacity,
    required this.problemGlowAlpha,
  });

  final BorderRadius borderRadius;
  final double phase;
  final Color borderColor;
  final Color glowColor;
  final Color problemGlowColor;
  final double thinkingOpacity;
  final double problemGlowAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final outerRRect = borderRadius.toRRect(rect);
    final strokeRRect = borderRadius.toRRect(rect.deflate(0.5));

    // 1. 기본/상태 보간 보더
    canvas.drawRRect(
      strokeRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = borderColor,
    );

    // 2. 오류/경고 시 미세한 이너 글로우
    if (problemGlowAlpha > 0.001) {
      canvas.save();
      canvas.clipRRect(outerRRect);
      canvas.drawRRect(
        outerRRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..color = problemGlowColor.withValues(alpha: problemGlowAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
      );
      canvas.restore();
    }

    // 3. 생각/분석 중일 때 테두리 안쪽을 따라 흐르는 이너 글로우
    if (thinkingOpacity > 0.001) {
      final angle = phase * math.pi * 2.0;
      final innerSweep = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2.0,
        transform: GradientRotation(angle),
        colors: [
          glowColor.withValues(alpha: 0.0),
          glowColor.withValues(alpha: 0.20 * thinkingOpacity),
          glowColor.withValues(alpha: 0.34 * thinkingOpacity),
          glowColor.withValues(alpha: 0.14 * thinkingOpacity),
          glowColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.22, 0.36, 0.52, 0.72],
      );

      final edgeSweep = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2.0,
        transform: GradientRotation(angle),
        colors: [
          glowColor.withValues(alpha: 0.0),
          glowColor.withValues(alpha: 0.46 * thinkingOpacity),
          glowColor.withValues(alpha: 0.0),
        ],
        stops: const [0.16, 0.36, 0.58],
      );

      canvas.save();
      canvas.clipRRect(outerRRect);
      canvas.drawRRect(
        outerRRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.0
          ..shader = innerSweep.createShader(rect)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0),
      );
      canvas.drawRRect(
        strokeRRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..shader = edgeSweep.createShader(rect),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant AiBannerBorderPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.glowColor != glowColor ||
        oldDelegate.problemGlowColor != problemGlowColor ||
        oldDelegate.thinkingOpacity != thinkingOpacity ||
        oldDelegate.problemGlowAlpha != problemGlowAlpha ||
        oldDelegate.borderRadius != borderRadius;
  }
}
