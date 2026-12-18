import 'package:material_ui/material_ui.dart';

enum AppLogLevel {
  info,
  warning,
  error,
}

class AppLogEntry {
  const AppLogEntry({
    required this.timestamp,
    required this.level,
    required this.message,
  });

  final DateTime timestamp;
  final AppLogLevel level;
  final String message;
}

class _AppLogController extends ChangeNotifier {
  static const int _maxEntries = 500;
  final List<AppLogEntry> _entries = [];

  List<AppLogEntry> get entries => _entries;

  void add(AppLogLevel level, String message) {
    _entries.add(
      AppLogEntry(
        timestamp: DateTime.now(),
        level: level,
        message: message,
      ),
    );
    if (_entries.length > _maxEntries) {
      _entries.removeAt(0);
    }
    notifyListeners();
  }

  void clear() {
    if (_entries.isEmpty) return;
    _entries.clear();
    notifyListeners();
  }
}

/// 앱 실행 중에만 메모리에 유지되는 세션 로거 (디스크 저장 없음 · 종료 시 초기화)
abstract final class AppLogger {
  static final _AppLogController _controller = _AppLogController();

  static Listenable get listenable => _controller;

  static List<AppLogEntry> get entries => List.unmodifiable(_controller.entries);

  static void info(String message) =>
      _controller.add(AppLogLevel.info, message);

  static void warning(String message) =>
      _controller.add(AppLogLevel.warning, message);

  static void error(String message) =>
      _controller.add(AppLogLevel.error, message);

  static void clear() => _controller.clear();
}
