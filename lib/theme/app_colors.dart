import 'package:material_ui/material_ui.dart';

import '../models/nutrient_type.dart';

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
  static const Color surfaceBorder = Color(0xA6363636);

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
  static const Color accentBlue = Color(0xFF38BDF8);

  // Reserved Chromatic Palette (차후 그래프·카테고리 구분용 추출 유채색)
  static const Color paletteBlue = Color(0xFF3D7BFF);
  static const Color palettePurple = Color(0xFFD77BF2);
  static const Color paletteOrange = Color(0xFFFF7A1A);
  static const Color paletteYellow = Color(0xFFFFBE1A);
  static const Color paletteGreen = Color(0xFF34C759);
  static const Color paletteRed = Color(0xFFE5484D);
  static const Color palettePink = Color(0xFFFF5C9E);

  /// 영양소별 통일 색상 매핑 (`paletteGreen`은 목표 적합 시맨틱 색으로 분리)
  static Color colorForNutrient(NutrientType type) {
    switch (type) {
      case NutrientType.carbs:
      case NutrientType.sugar:
        return paletteYellow;
      case NutrientType.protein:
        return paletteBlue;
      case NutrientType.fat:
      case NutrientType.saturatedFat:
      case NutrientType.transFat:
        return paletteOrange;
      case NutrientType.sodium:
        return palettePurple;
      case NutrientType.cholesterol:
        return palettePink;
    }
  }

  // Semantic
  static const Color danger = Color(0xFFEF4444);
  static const Color dangerDark = Color(0xFF991B1B);
  static const Color dangerSoft = Color(0x29EF4444);
  static const Color warning = Color(0xFFF59E0B);
}
