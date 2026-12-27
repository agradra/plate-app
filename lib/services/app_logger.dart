import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';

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
    this.detail,
  });

  final DateTime timestamp;
  final AppLogLevel level;
  final String message;
  final String? detail;
}

class _AppLogController extends ChangeNotifier {
  final Queue<AppLogEntry> _entries = Queue<AppLogEntry>();
  List<AppLogEntry>? _cachedSnapshot;

  List<AppLogEntry> get entries =>
      _cachedSnapshot ??= List<AppLogEntry>.unmodifiable(_entries);

  void add(AppLogLevel level, String message, {String? detail}) {
    final trimmedDetail = detail?.trim();
    _entries.addLast(
      AppLogEntry(
        timestamp: DateTime.now(),
        level: level,
        message: AppLogger.redactSecrets(message),
        detail: (trimmedDetail != null && trimmedDetail.isNotEmpty)
            ? AppLogger.redactSecrets(trimmedDetail)
            : null,
      ),
    );
    while (_entries.length > AppLogger.maxEntries) {
      _entries.removeFirst();
    }
    _cachedSnapshot = null;
    notifyListeners();
  }

  void clear() {
    if (_entries.isEmpty) return;
    _entries.clear();
    _cachedSnapshot = null;
    notifyListeners();
  }
}

/// 앱 실행 중에만 메모리에 유지되는 개발자용 세션 로거 (최대 100건 FIFO 큐 · 종료 시 초기화)
abstract final class AppLogger {
  static const int maxEntries = 100;
  static const JsonEncoder _prettyJsonEncoder = JsonEncoder.withIndent('  ');

  static final _AppLogController _controller = _AppLogController();

  static final RegExp _queryKeyPattern = RegExp(
    r'([?&](?:key|serviceKey|api_key)=)[^&\s\)\]]+',
    caseSensitive: false,
  );

  static Listenable get listenable => _controller;

  static List<AppLogEntry> get entries => _controller.entries;

  /// URL 쿼리에 포함될 수 있는 API 키를 마스킹
  static String redactSecrets(String text) {
    return text.replaceAllMapped(_queryKeyPattern, (m) => '${m.group(1)}***');
  }

  /// 이미 파싱된 Map/List/객체를 jsonDecode 왕복 없이 보기 좋게 포맷
  static String formatObjectForLog(Object? value, {int maxChars = 6000}) {
    final formatted = _prettyJsonEncoder.convert(_compactLargeFields(value));
    if (formatted.length > maxChars) {
      return '${formatted.substring(0, maxChars)}\n... (총 ${formatted.length}자 중 생략)';
    }
    return formatted;
  }

  /// JSON 문자열을 보기 좋게 포맷하고, 대용량 base64 필드는 길이로 축약
  static String formatJsonForLog(String raw, {int maxChars = 6000}) {
    try {
      return formatObjectForLog(jsonDecode(raw), maxChars: maxChars);
    } catch (_) {
      final trimmed = raw.trim();
      if (trimmed.length > maxChars) {
        return '${trimmed.substring(0, maxChars)}\n... (총 ${trimmed.length}자 중 생략)';
      }
      return trimmed;
    }
  }

  static Object? _compactLargeFields(Object? value) {
    if (value is Map) {
      final result = <String, Object?>{};
      for (final entry in value.entries) {
        final key = entry.key.toString();
        final v = entry.value;
        if (key == 'data' && v is String && v.length > 256) {
          result[key] = '<base64 ${v.length} chars>';
        } else {
          result[key] = _compactLargeFields(v);
        }
      }
      return result;
    }
    if (value is List) {
      return value.map(_compactLargeFields).toList(growable: false);
    }
    if (value is String && value.length > 4000) {
      return '${value.substring(0, 4000)}... (${value.length}자 중 생략)';
    }
    return value;
  }

  static void info(String message, {String? detail}) =>
      _controller.add(AppLogLevel.info, message, detail: detail);

  static void warning(String message, {String? detail}) =>
      _controller.add(AppLogLevel.warning, message, detail: detail);

  static void error(String message, {String? detail}) =>
      _controller.add(AppLogLevel.error, message, detail: detail);

  static void clear() => _controller.clear();
}
