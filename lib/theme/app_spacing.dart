import 'package:material_ui/material_ui.dart';

/// 간격 및 모서리 반경 토큰 (벤토 위젯 스타일)
abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double xs2 = 6;
  static const double sm = 8;
  static const double md2 = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  static const double radiusSm = 10;
  static const double radiusMd = 16;
  static const double radiusLg = 22;
  static const double radiusFull = 999;

  // 벤토(Bento) 그리드 공용 반경 · 간격
  static const double bentoOuterRadius = 20;
  static const double bentoInnerRadius = 8;
  static const double bentoGap = 6;

  static const double buttonHeightSm = 44;
  static const double buttonHeightLg = 50;

  static const double headerHeight = 60;

  static BorderRadius bentoListRadius(int index, int count) {
    const outer = Radius.circular(bentoOuterRadius);
    const inner = Radius.circular(bentoInnerRadius);
    if (count <= 1) return const BorderRadius.all(outer);
    if (index == 0) {
      return const BorderRadius.vertical(top: outer, bottom: inner);
    }
    if (index == count - 1) {
      return const BorderRadius.vertical(top: inner, bottom: outer);
    }
    return const BorderRadius.all(inner);
  }
}
