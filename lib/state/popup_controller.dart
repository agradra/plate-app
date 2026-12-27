import 'package:material_ui/material_ui.dart';
import 'safe_change_notifier.dart';

typedef PlatePopupBuilder = Widget Function(
  BuildContext context,
  VoidCallback close,
);

/// 앱 전역에서 띄우는 하단 상승 팝업 요청 명세
class PlatePopupRequest {
  const PlatePopupRequest({
    required this.builder,
    this.heightFactor,
    this.height,
    this.title,
    this.barrierDismissible = true,
    this.showCloseButton = true,
    this.trailingAction,
    this.allowExpand = true,
    this.fitContent = false,
  });

  final PlatePopupBuilder builder;
  final double? heightFactor;
  final double? height;
  final String? title;
  final bool barrierDismissible;
  final bool showCloseButton;
  final Widget? trailingAction;
  final bool allowExpand;
  final bool fitContent;
}

/// 개별 팝업 인스턴스 엔트리
class PlatePopupEntry {
  PlatePopupEntry({
    required this.id,
    required this.request,
  });

  final int id;
  final PlatePopupRequest request;
  bool isVisible = true;
  bool Function()? backHandler;
}

/// 어느 탭에서나 하단에서 올라오는 팝업을 독립 스택으로 열고 닫을 수 있도록 관리하는 컨트롤러
class PlatePopupController extends ChangeNotifier with SafeChangeNotifier {
  final List<PlatePopupEntry> _entries = [];
  int _nextId = 0;

  List<PlatePopupEntry> get entries => List.unmodifiable(_entries);

  PlatePopupEntry? get _topVisibleEntry {
    for (var i = _entries.length - 1; i >= 0; i--) {
      if (_entries[i].isVisible) return _entries[i];
    }
    return null;
  }

  bool get isOpen => _topVisibleEntry != null;

  void setBackHandler(bool Function()? handler) {
    final top = _topVisibleEntry;
    if (top == null) return;
    top.backHandler = handler;
  }

  void clearBackHandler(bool Function() handler) {
    for (final entry in _entries) {
      if (identical(entry.backHandler, handler)) {
        entry.backHandler = null;
      }
    }
  }

  int open(PlatePopupRequest request) {
    final entry = PlatePopupEntry(
      id: ++_nextId,
      request: request,
    );
    _entries.add(entry);
    safeNotify();
    return entry.id;
  }

  void handleSystemBack() {
    final top = _topVisibleEntry;
    if (top == null) return;
    if (top.backHandler?.call() ?? false) return;
    closeEntry(top.id);
  }

  void close() {
    final top = _topVisibleEntry;
    if (top == null) return;
    closeEntry(top.id);
  }

  void closeEntry(int id) {
    if (isDisposed) return;
    for (final entry in _entries) {
      if (entry.id == id && entry.isVisible) {
        entry.isVisible = false;
        safeNotify();
        return;
      }
    }
  }

  void removeAfterDismiss(int id) {
    if (isDisposed) return;
    final index =
        _entries.indexWhere((entry) => entry.id == id && !entry.isVisible);
    if (index == -1) return;
    _entries.removeAt(index);
    safeNotify();
  }
}
