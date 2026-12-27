import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../models/ai_meal_models.dart';
import '../gemini_service.dart';

/// Gemini REST/SSE HTTP 전송 및 취소 제어 유틸리티 (keep-alive 공유 풀 사용)
abstract final class GeminiHttpTransport {
  static HttpClient? _sharedClient;

  static HttpClient _client() {
    return _sharedClient ??= (HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..idleTimeout = const Duration(seconds: 30));
  }

  static void closeSharedClient() {
    _sharedClient?.close(force: true);
    _sharedClient = null;
  }

  static Future<GeminiHttpResponse> defaultHttpGet(
    Uri uri, {
    Map<String, String> headers = const {},
  }) async {
    final request = await _client().getUrl(uri);
    headers.forEach(request.headers.set);
    try {
      final response =
          await request.close().timeout(const Duration(seconds: 10));
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 10));
      return GeminiHttpResponse(
        statusCode: response.statusCode,
        body: body,
      );
    } on TimeoutException {
      request.abort();
      rethrow;
    }
  }

  static Future<GeminiHttpResponse> defaultHttpPostBytes(
    Uri uri,
    Map<String, String> headers,
    Uint8List bytes, {
    AiCancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      throw const AiCancelledException();
    }
    HttpClientRequest? activeRequest;
    final unsubscribe = cancelToken?.onCancel(() {
      activeRequest?.abort(const AiCancelledException());
    });
    try {
      final request = await _client().postUrl(uri);
      activeRequest = request;
      if (cancelToken?.isCancelled ?? false) {
        request.abort(const AiCancelledException());
        throw const AiCancelledException();
      }
      headers.forEach(request.headers.set);
      request.contentLength = bytes.length;
      request.add(bytes);
      final response =
          await request.close().timeout(const Duration(seconds: 60));
      final responseBody = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 60));
      return GeminiHttpResponse(
        statusCode: response.statusCode,
        body: responseBody,
      );
    } on TimeoutException {
      activeRequest?.abort();
      rethrow;
    } finally {
      unsubscribe?.call();
    }
  }

  static Future<GeminiHttpResponse> defaultHttpPost(
    Uri uri,
    Map<String, String> headers,
    String body, {
    AiCancelToken? cancelToken,
  }) {
    return defaultHttpPostBytes(
      uri,
      headers,
      Uint8List.fromList(utf8.encode(body)),
      cancelToken: cancelToken,
    );
  }

  static Future<GeminiHttpResponse> defaultHttpPostStream(
    Uri uri,
    Map<String, String> headers,
    String body, {
    required void Function(String data) onSseData,
    AiCancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      throw const AiCancelledException();
    }
    HttpClientRequest? activeRequest;
    StreamSubscription<String>? activeSubscription;
    Completer<void>? streamCompleter;
    final unsubscribe = cancelToken?.onCancel(() {
      final sub = activeSubscription;
      if (sub != null) {
        unawaited(sub.cancel());
      }
      activeRequest?.abort(const AiCancelledException());
      if (streamCompleter != null && !streamCompleter.isCompleted) {
        streamCompleter.completeError(const AiCancelledException());
      }
    });
    try {
      final bytes = Uint8List.fromList(utf8.encode(body));
      final request = await _client().postUrl(uri);
      activeRequest = request;
      if (cancelToken?.isCancelled ?? false) {
        request.abort(const AiCancelledException());
        throw const AiCancelledException();
      }
      headers.forEach(request.headers.set);
      request.contentLength = bytes.length;
      request.add(bytes);
      final response =
          await request.close().timeout(const Duration(seconds: 120));

      if (response.statusCode != 200) {
        final errorBody = await response
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 30));
        return GeminiHttpResponse(
          statusCode: response.statusCode,
          body: errorBody,
        );
      }

      final dataLines = <String>[];
      void flushEvent() {
        if (dataLines.isEmpty) return;
        final payload = dataLines.join('\n').trim();
        dataLines.clear();
        if (payload.isNotEmpty && payload != '[DONE]') {
          onSseData(payload);
        }
      }

      final completer = Completer<void>();
      streamCompleter = completer;
      final lineStream = response
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .timeout(const Duration(seconds: 120));

      activeSubscription = lineStream.listen(
        (line) {
          if (cancelToken?.isCancelled ?? false) {
            if (!completer.isCompleted) {
              completer.completeError(const AiCancelledException());
            }
            return;
          }
          if (line.isEmpty) {
            flushEvent();
          } else if (line.startsWith('data:')) {
            dataLines.add(line.substring(5).trimLeft());
          }
        },
        onError: (Object err, StackTrace st) {
          if (!completer.isCompleted) {
            completer.completeError(err, st);
          }
        },
        onDone: () {
          try {
            flushEvent();
            if (!completer.isCompleted) {
              completer.complete();
            }
          } catch (err, st) {
            if (!completer.isCompleted) {
              completer.completeError(err, st);
            }
          }
        },
        cancelOnError: true,
      );

      await completer.future;
      return const GeminiHttpResponse(statusCode: 200, body: '');
    } on TimeoutException {
      activeRequest?.abort();
      rethrow;
    } finally {
      final sub = activeSubscription;
      activeSubscription = null;
      if (sub != null) {
        unawaited(sub.cancel());
      }
      unsubscribe?.call();
    }
  }

  static GeminiApiException mapStandardHttpError({
    required String operationLabel,
    required String normalizedModel,
    required String fallbackLabel,
    required int statusCode,
    required String? errorStatus,
    required String safeMessage,
  }) {
    if (statusCode == 400 || statusCode == 401 || statusCode == 403) {
      return GeminiApiException(
        'API 키 또는 요청 형식을 확인해 주세요 (HTTP $statusCode)',
        statusCode: statusCode,
        detailLog:
            'Gemini $operationLabel 오류 ($statusCode${errorStatus != null ? ' $errorStatus' : ''}): $safeMessage',
      );
    }
    if (statusCode == 404) {
      return GeminiApiException(
        '운용 중이지 않거나 잘못된 모델명입니다',
        statusCode: statusCode,
        detailLog:
            'Gemini 모델 오류 ($statusCode): model=$normalizedModel / $safeMessage',
      );
    }
    return GeminiApiException(
      '$fallbackLabel (HTTP $statusCode)',
      statusCode: statusCode,
      detailLog: 'Gemini $operationLabel 오류 ($statusCode): $safeMessage',
    );
  }
}
