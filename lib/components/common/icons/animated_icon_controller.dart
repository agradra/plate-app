import 'package:material_ui/material_ui.dart';

/// 애니메이션 아이콘의 외부 트리거(재생/정지)를 제어하는 공용 컨트롤러
class AnimatedIconController {
  VoidCallback? _onStart;

  void startAnimation() => _onStart?.call();

  void attach(VoidCallback onStart, [VoidCallback? _]) {
    _onStart = onStart;
  }

  void detach(VoidCallback onStart) {
    if (_onStart == onStart) {
      _onStart = null;
    }
  }
}
