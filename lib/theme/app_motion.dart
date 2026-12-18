import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// 앱 전체에서 사용하는 모션(스프링 물리 · 속도 · 이징) 토큰
abstract final class AppMotion {
  // Svelte SpringDropdown 물리 프리셋 기반 스프링 토큰 (mass: 1.0)
  /// 목록/버튼이 부드럽게 펼쳐지며 약간의 탄성 오버슈트가 느껴지는 스프링 (k=300, c=23)
  static const SpringDescription expandSpring = SpringDescription(
    mass: 1.0,
    stiffness: 300.0,
    damping: 23.0,
  );

  /// 불투명도 등 깔끔하게 감쇠하는 페이드 스프링 (k=400, c=34)
  static const SpringDescription fadeSpring = SpringDescription(
    mass: 1.0,
    stiffness: 400.0,
    damping: 34.0,
  );

  /// 버튼 눌림/복귀 등 경쾌한 피드백 스프링 (k=500, c=18)
  static const SpringDescription pressSpring = SpringDescription(
    mass: 1.0,
    stiffness: 500.0,
    damping: 18.0,
  );

  /// 슬롯/텍스트 교체 시 부드럽게 안착하는 스프링 (k=340, c=26)
  static const SpringDescription settleSpring = SpringDescription(
    mass: 1.0,
    stiffness: 340.0,
    damping: 26.0,
  );

  /// Gooey/액션 버튼이 통통 튀며 분리·결합되는 탄성 스프링 (k=320, c=18)
  static const SpringDescription bouncySpring = SpringDescription(
    mass: 1.0,
    stiffness: 320.0,
    damping: 18.0,
  );

  static const Tolerance springTolerance = Tolerance(
    distance: 0.002,
    velocity: 0.02,
  );

  /// 접근성(모션 축소) 활성화 시 오버슈트 없이 임계 감쇠로 변환 (c = 2 * sqrt(k * m))
  static SpringDescription reducedOf(SpringDescription spring) {
    return SpringDescription(
      mass: spring.mass,
      stiffness: spring.stiffness,
      damping: 2.0 * math.sqrt(spring.stiffness * spring.mass),
    );
  }

  // 일반 Duration / Curve 토큰
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 260);
  static const Duration page = Duration(milliseconds: 280);

  static const Curve standardCurve = Curves.easeOutCubic;
}
