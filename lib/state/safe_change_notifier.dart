import 'package:material_ui/material_ui.dart';

/// `dispose()` 이후 비동기 콜백에서 `notifyListeners()` 호출로 인한 예외를 방지하는 믹스인
mixin SafeChangeNotifier on ChangeNotifier {
  bool _disposed = false;

  bool get isDisposed => _disposed;

  void safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
