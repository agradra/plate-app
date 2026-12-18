import 'package:material_ui/material_ui.dart';

/// 앱 전체에서 사용하는 다크 흑백(모노크롬) 기반 색상 토큰
abstract final class AppColors {
  // Background & Surface (딥 블랙 + 매트 다크 그레이)
  static const Color background = Color(0xFF090909);
  static const Color surface = Color(0xFF181818);
  static const Color surfaceElevated = Color(0xFF222222);
  static const Color surfaceSubtle = Color(0xFF2A2A2A);

  // Border & Divider
  static const Color border = Color(0xFF272727);
  static const Color borderStrong = Color(0xFF363636);

  // Text
  static const Color textPrimary = Color(0xFFF5F5F5);
  static const Color textSecondary = Color(0xFF949494);
  static const Color textMuted = Color(0xFF5A5A5A);
  static const Color textOnAccent = Color(0xFF090909);

  // Brand / Base Theme (흑백 고대비)
  static const Color primary = Color(0xFFF5F5F5);
  static const Color scrim = Color(0xFF000000);

  // Data Signal Colors (차트·지표 등 필요한 포인트에만 절제해서 사용)
  static const Color accent = Color(0xFF34D399);
  static const Color accentOrange = Color(0xFFFF5C28);
  static const Color accentBlue = Color(0xFF38BDF8);
  static const Color accentAmber = Color(0xFFFBBF24);

  // Semantic
  static const Color danger = Color(0xFFEF4444);
  static const Color dangerSoft = Color(0x29EF4444);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningSoft = Color(0x29F59E0B);

  // Gauge fills & leading edge accents
  static const Color gaugeFill = Color(0x29F5F5F5);
  static const Color gaugeEdge = Color(0x52F5F5F5);
  static const Color dangerGaugeEdge = Color(0x73EF4444);
  static const Color warningGaugeEdge = Color(0x73F59E0B);
}
