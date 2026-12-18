import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/ai_meal_models.dart';
import 'app_logger.dart';

enum GeminiTestStatus {
  idle,
  testing,
  valid,
  invalidApiKey,
  invalidModel,
  error,
}

class GeminiTestResult {
  const GeminiTestResult({
    required this.status,
    required this.shortMessage,
    required this.detailLog,
    this.statusCode,
    this.thinkingSupported,
  });

  final GeminiTestStatus status;
  final String shortMessage;
  final String detailLog;
  final int? statusCode;
  final bool? thinkingSupported;
}

class GeminiHttpResponse {
  const GeminiHttpResponse({
    required this.statusCode,
    required this.body,
  });

  final int statusCode;
  final String body;
}

class GeminiApiException implements Exception {
  const GeminiApiException(
    this.message, {
    this.detailLog,
    this.statusCode,
  });

  final String message;
  final String? detailLog;
  final int? statusCode;

  @override
  String toString() => message;
}

class AiCancelledException implements Exception {
  const AiCancelledException();
}

typedef GeminiHttpGet = Future<GeminiHttpResponse> Function(Uri uri);
typedef GeminiHttpPost = Future<GeminiHttpResponse> Function(
  Uri uri,
  Map<String, String> headers,
  String body, {
  AiCancelToken? cancelToken,
});
typedef GeminiHttpPostBytes = Future<GeminiHttpResponse> Function(
  Uri uri,
  Map<String, String> headers,
  Uint8List bytes, {
  AiCancelToken? cancelToken,
});
typedef GeminiHttpPostStream = Future<GeminiHttpResponse> Function(
  Uri uri,
  Map<String, String> headers,
  String body, {
  required void Function(String data) onSseData,
  AiCancelToken? cancelToken,
});

/// Gemini REST API 연결 검증, Files API 업로드, 구조화 식단 분석(SSE 스트리밍) 서비스
class GeminiService {
  const GeminiService({
    this.httpGet,
    this.httpPost,
    this.httpPostBytes,
    this.httpPostStream,
    this.retryDelay = const Duration(seconds: 2),
    this.maxOverloadRetries = 10,
  });

  final GeminiHttpGet? httpGet;
  final GeminiHttpPost? httpPost;
  final GeminiHttpPostBytes? httpPostBytes;
  final GeminiHttpPostStream? httpPostStream;
  final Duration retryDelay;
  final int maxOverloadRetries;

  bool get supportsFileUpload => httpPostBytes != null || httpPost == null;

  static Future<GeminiHttpResponse> _defaultHttpGet(Uri uri) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(uri);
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
    } finally {
      client.close(force: true);
    }
  }

  static Future<GeminiHttpResponse> _defaultHttpPostBytes(
    Uri uri,
    Map<String, String> headers,
    Uint8List bytes, {
    AiCancelToken? cancelToken,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    final unsubscribe =
        cancelToken?.onCancel(() => client.close(force: true));
    try {
      final request = await client.postUrl(uri);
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
    } finally {
      unsubscribe?.call();
      client.close(force: true);
    }
  }

  static Future<GeminiHttpResponse> _defaultHttpPost(
    Uri uri,
    Map<String, String> headers,
    String body, {
    AiCancelToken? cancelToken,
  }) {
    return _defaultHttpPostBytes(
      uri,
      headers,
      Uint8List.fromList(utf8.encode(body)),
      cancelToken: cancelToken,
    );
  }

  static Future<GeminiHttpResponse> _defaultHttpPostStream(
    Uri uri,
    Map<String, String> headers,
    String body, {
    required void Function(String data) onSseData,
    AiCancelToken? cancelToken,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    final unsubscribe =
        cancelToken?.onCancel(() => client.close(force: true));
    try {
      final bytes = Uint8List.fromList(utf8.encode(body));
      final request = await client.postUrl(uri);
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

      final lineStream = response
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .timeout(const Duration(seconds: 120));

      await for (final line in lineStream) {
        if (cancelToken?.isCancelled ?? false) {
          throw const AiCancelledException();
        }
        if (line.isEmpty) {
          flushEvent();
        } else if (line.startsWith('data:')) {
          dataLines.add(line.substring(5).trimLeft());
        }
      }
      flushEvent();

      return const GeminiHttpResponse(statusCode: 200, body: '');
    } finally {
      unsubscribe?.call();
      client.close(force: true);
    }
  }

  String _normalizeModel(String model) {
    var normalized = model.trim();
    if (normalized.startsWith('models/')) {
      normalized = normalized.substring('models/'.length);
    }
    return normalized;
  }

  String _redactApiKey(String text, String apiKey) {
    if (apiKey.isEmpty) return text;
    return text.replaceAll(apiKey, '***');
  }

  ({String? status, String message}) _extractErrorInfo(String responseBody) {
    final errorMap = _tryDecodeMap(responseBody);
    final errorObj = errorMap?['error'];
    final errorStatus = errorObj is Map ? errorObj['status']?.toString() : null;
    final errorMessage = errorObj is Map
        ? (errorObj['message']?.toString() ?? responseBody)
        : responseBody;
    return (status: errorStatus, message: errorMessage);
  }

  Future<GeminiTestResult> testConnection({
    required String apiKey,
    required String model,
  }) async {
    final trimmedKey = apiKey.trim();
    final normalizedModel = _normalizeModel(model);

    if (trimmedKey.isEmpty) {
      return const GeminiTestResult(
        status: GeminiTestStatus.invalidApiKey,
        shortMessage: 'API 키를 입력해 주세요',
        detailLog: 'Gemini 테스트 실패: API 키가 비어 있습니다.',
      );
    }

    if (normalizedModel.isEmpty) {
      return const GeminiTestResult(
        status: GeminiTestStatus.invalidModel,
        shortMessage: '모델명을 입력해 주세요',
        detailLog: 'Gemini 테스트 실패: 모델명이 비어 있습니다.',
      );
    }

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/'
      '${Uri.encodeComponent(normalizedModel)}'
      '?key=${Uri.encodeQueryComponent(trimmedKey)}',
    );

    try {
      final response = await (httpGet ?? _defaultHttpGet)(uri);
      final code = response.statusCode;

      if (code == 200) {
        final decoded = _tryDecodeMap(response.body);
        final name = decoded?['name'] ?? 'models/$normalizedModel';
        final displayName = decoded?['displayName'] ?? normalizedModel;
        final inputLimit = decoded?['inputTokenLimit'];
        final outputLimit = decoded?['outputTokenLimit'];
        final thinkingSupported = decoded?['thinking'] as bool?;
        final methods = (decoded?['supportedGenerationMethods'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const <String>[];

        if (methods.isNotEmpty && !methods.contains('generateContent')) {
          return GeminiTestResult(
            status: GeminiTestStatus.invalidModel,
            statusCode: code,
            thinkingSupported: thinkingSupported,
            shortMessage: '텍스트 생성을 지원하지 않는 모델입니다',
            detailLog:
                'Gemini 모델 확인 실패 ($code): $name ($displayName) / supportedGenerationMethods=$methods',
          );
        }

        return GeminiTestResult(
          status: GeminiTestStatus.valid,
          statusCode: code,
          thinkingSupported: thinkingSupported,
          shortMessage: '유효한 API 키 · 운용 중인 모델입니다',
          detailLog:
              'Gemini 연결 성공 ($code): name=$name, displayName=$displayName, '
              'thinking=$thinkingSupported, inputLimit=$inputLimit, '
              'outputLimit=$outputLimit, methods=$methods',
        );
      }

      final err = _extractErrorInfo(response.body);
      if (code == 400) {
        final lowerMsg = err.message.toLowerCase();
        final lowerStatus = (err.status ?? '').toLowerCase();
        final isKeyError = lowerStatus.contains('api_key') ||
            lowerMsg.contains('api key') ||
            lowerMsg.contains('api_key');
        if (!isKeyError) {
          final isModelError = lowerMsg.contains('model');
          return GeminiTestResult(
            status: isModelError
                ? GeminiTestStatus.invalidModel
                : GeminiTestStatus.error,
            statusCode: code,
            shortMessage: isModelError
                ? '운용 중이지 않거나 잘못된 모델명입니다'
                : '요청 형식을 확인해 주세요 (HTTP $code)',
            detailLog:
                'Gemini 연결 오류 ($code${err.status != null ? ' ${err.status}' : ''}): '
                '${_redactApiKey(err.message, trimmedKey)}',
          );
        }
      }
      if (code == 400 || code == 401 || code == 403) {
        return GeminiTestResult(
          status: GeminiTestStatus.invalidApiKey,
          statusCode: code,
          shortMessage: '유효하지 않은 API 키입니다',
          detailLog:
              'Gemini API 키 오류 ($code${err.status != null ? ' ${err.status}' : ''}): '
              '${_redactApiKey(err.message, trimmedKey)}',
        );
      }

      if (code == 404) {
        return GeminiTestResult(
          status: GeminiTestStatus.invalidModel,
          statusCode: code,
          shortMessage: '운용 중이지 않거나 잘못된 모델명입니다',
          detailLog:
              'Gemini 모델 조회 실패 ($code${err.status != null ? ' ${err.status}' : ''}): '
              'model=$normalizedModel / ${_redactApiKey(err.message, trimmedKey)}',
        );
      }

      return GeminiTestResult(
        status: GeminiTestStatus.error,
        statusCode: code,
        shortMessage: '연결 테스트 실패 (HTTP $code)',
        detailLog:
            'Gemini 응답 오류 ($code): ${_redactApiKey(err.message, trimmedKey)}',
      );
    } catch (e) {
      return GeminiTestResult(
        status: GeminiTestStatus.error,
        shortMessage: '네트워크 오류가 발생했습니다',
        detailLog: 'Gemini 연결 예외: ${_redactApiKey('$e', trimmedKey)}',
      );
    }
  }

  /// 429/503 과부하 시 지수 백오프 재시도 + 취소/타임아웃 공통 래퍼
  Future<T> _executeWithOverloadRetry<T>({
    required String operationLabel,
    required String apiKeyForRedaction,
    required String payloadKb,
    required Future<GeminiHttpResponse> Function() send,
    required T Function(GeminiHttpResponse response, int elapsedMs) onSuccess,
    required GeminiApiException Function(
      int statusCode,
      String? errorStatus,
      String errorMessage,
    ) onHttpError,
    required String timeoutUserMessage,
    required String networkUserMessage,
    AiCancelToken? cancelToken,
    VoidCallback? onOverloadedRetry,
  }) async {
    var attempt = 0;
    while (true) {
      if (cancelToken?.isCancelled ?? false) {
        throw const AiCancelledException();
      }
      attempt++;
      final sw = Stopwatch()..start();

      try {
        final response = await send();
        if (cancelToken?.isCancelled ?? false) {
          throw const AiCancelledException();
        }

        final code = response.statusCode;
        if (code == 200) {
          return onSuccess(response, sw.elapsedMilliseconds);
        }

        final err = _extractErrorInfo(response.body);
        final safeMsg = _redactApiKey(err.message, apiKeyForRedaction);

        if (_isOverloadedOrRateLimited(code, err.status)) {
          if (attempt > maxOverloadRetries) {
            throw GeminiApiException(
              '요청 한도 또는 서버 혼잡으로 실패했습니다. 잠시 후 다시 시도해 주세요',
              detailLog:
                  'Gemini $operationLabel 재시도 한도($maxOverloadRetries회) 초과 ($code): $safeMsg',
            );
          }
          AppLogger.warning(
            'Gemini $operationLabel 대기/재시도 #$attempt ($code${err.status != null ? ' ${err.status}' : ''})',
          );
          onOverloadedRetry?.call();
          // 지수 백오프 (첫 시도는 retryDelay 그대로, 최대 8배 캡)
          final multiplier = math.min(8, 1 << math.min(attempt - 1, 3));
          await _cancellableDelay(
            Duration(milliseconds: retryDelay.inMilliseconds * multiplier),
            cancelToken,
          );
          continue;
        }

        throw onHttpError(code, err.status, safeMsg);
      } on AiCancelledException {
        rethrow;
      } on GeminiApiException {
        rethrow;
      } on TimeoutException catch (e) {
        if (cancelToken?.isCancelled ?? false) {
          throw const AiCancelledException();
        }
        throw GeminiApiException(
          timeoutUserMessage,
          detailLog:
              'Gemini $operationLabel 타임아웃 (${sw.elapsedMilliseconds}ms, ${payloadKb}KB): '
              '${_redactApiKey('$e', apiKeyForRedaction)}',
        );
      } catch (e) {
        if (cancelToken?.isCancelled ?? false) {
          throw const AiCancelledException();
        }
        throw GeminiApiException(
          networkUserMessage,
          detailLog:
              'Gemini $operationLabel 예외 (${sw.elapsedMilliseconds}ms, ${payloadKb}KB): '
              '${_redactApiKey('$e', apiKeyForRedaction)}',
        );
      }
    }
  }

  Future<GeminiUploadedFile> uploadFile({
    required String apiKey,
    required Uint8List bytes,
    required String mimeType,
    AiCancelToken? cancelToken,
    VoidCallback? onOverloadedRetry,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      throw const GeminiApiException('설정 탭에서 Gemini API 키를 먼저 입력해 주세요');
    }

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/upload/v1beta/files'
      '?uploadType=media&key=${Uri.encodeQueryComponent(trimmedKey)}',
    );
    final headers = <String, String>{'Content-Type': mimeType};
    final sizeKb = (bytes.length / 1024).toStringAsFixed(1);

    return _executeWithOverloadRetry<GeminiUploadedFile>(
      operationLabel: '파일 업로드',
      apiKeyForRedaction: trimmedKey,
      payloadKb: sizeKb,
      cancelToken: cancelToken,
      onOverloadedRetry: onOverloadedRetry,
      timeoutUserMessage: '파일 업로드 시간이 초과되었습니다. 다시 시도해 주세요',
      networkUserMessage: '파일 업로드 중 네트워크 오류가 발생했습니다',
      send: () => (httpPostBytes ?? _defaultHttpPostBytes)(
        uri,
        headers,
        bytes,
        cancelToken: cancelToken,
      ),
      onSuccess: (response, elapsedMs) {
        final decoded = _tryDecodeMap(response.body);
        final fileObj = decoded?['file'] is Map
            ? Map<String, dynamic>.from(decoded!['file'] as Map)
            : decoded;
        final name = (fileObj?['name'] ?? '').toString().trim();
        final fileUri = (fileObj?['uri'] ?? '').toString().trim();
        final resolvedMime =
            (fileObj?['mimeType'] ?? mimeType).toString().trim();

        if (fileUri.isEmpty) {
          throw GeminiApiException(
            '파일 업로드 응답을 해석할 수 없습니다',
            detailLog: 'Gemini Files 업로드 응답 누락: ${response.body}',
          );
        }

        AppLogger.info(
          'Gemini 파일 업로드 완료 (${elapsedMs}ms, ${sizeKb}KB, uri=$fileUri)',
        );
        return GeminiUploadedFile(
          name: name,
          uri: fileUri,
          mimeType: resolvedMime.isEmpty ? mimeType : resolvedMime,
        );
      },
      onHttpError: (code, status, message) {
        if (code == 400 || code == 401 || code == 403) {
          return GeminiApiException(
            'API 키 또는 파일 형식을 확인해 주세요 (HTTP $code)',
            statusCode: code,
            detailLog:
                'Gemini 파일 업로드 오류 ($code${status != null ? ' $status' : ''}): $message',
          );
        }
        return GeminiApiException(
          '파일 업로드 실패 (HTTP $code)',
          statusCode: code,
          detailLog: 'Gemini 파일 업로드 오류 ($code): $message',
        );
      },
    );
  }

  Future<AiAnalysisResponse> analyzeMeals({
    required String apiKey,
    required String model,
    required List<Map<String, dynamic>> contents,
    required AiEstimationMode mode,
    Map<String, dynamic>? thinkingConfig,
    AiCancelToken? cancelToken,
    VoidCallback? onOverloadedRetry,
    void Function(String thoughtText)? onThoughtUpdate,
  }) async {
    final trimmedKey = apiKey.trim();
    final normalizedModel = _normalizeModel(model);

    if (trimmedKey.isEmpty) {
      throw const GeminiApiException('설정 탭에서 Gemini API 키를 먼저 입력해 주세요');
    }
    if (normalizedModel.isEmpty) {
      throw const GeminiApiException('설정 탭에서 Gemini 모델명을 입력해 주세요');
    }

    final useStreaming = httpPostStream != null || httpPost == null;
    final uri = useStreaming
        ? Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/'
            '${Uri.encodeComponent(normalizedModel)}:streamGenerateContent'
            '?alt=sse&key=${Uri.encodeQueryComponent(trimmedKey)}',
          )
        : Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/'
            '${Uri.encodeComponent(normalizedModel)}:generateContent'
            '?key=${Uri.encodeQueryComponent(trimmedKey)}',
          );

    final systemInstruction = _buildSystemInstruction(mode: mode);

    final generationConfig = <String, dynamic>{
      'responseMimeType': 'application/json',
      'responseSchema': _buildResponseSchema(mode: mode),
    };
    if (thinkingConfig != null && thinkingConfig.isNotEmpty) {
      final effectiveThinking = Map<String, dynamic>.from(thinkingConfig);
      if (useStreaming && effectiveThinking['thinkingBudget'] != 0) {
        effectiveThinking['includeThoughts'] = true;
      }
      generationConfig['thinkingConfig'] = effectiveThinking;
    }

    final payload = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': systemInstruction},
        ],
      },
      'contents': contents,
      'generationConfig': generationConfig,
    });

    final payloadKb = (utf8.encode(payload).length / 1024).toStringAsFixed(1);
    final headers = <String, String>{'Content-Type': 'application/json'};

    final thoughtBuffer = StringBuffer();
    final streamTextBuffer = StringBuffer();
    String? streamFinishReason;
    String? streamBlockReason;
    var hasStreamCandidate = false;

    return _executeWithOverloadRetry<AiAnalysisResponse>(
      operationLabel: '분석',
      apiKeyForRedaction: trimmedKey,
      payloadKb: payloadKb,
      cancelToken: cancelToken,
      onOverloadedRetry: onOverloadedRetry,
      timeoutUserMessage: '응답 시간이 초과되었습니다. 다시 시도해 주세요',
      networkUserMessage: '네트워크 오류가 발생했습니다',
      send: () {
        if (!useStreaming) {
          return (httpPost ?? _defaultHttpPost)(
            uri,
            headers,
            payload,
            cancelToken: cancelToken,
          );
        }
        thoughtBuffer.clear();
        streamTextBuffer.clear();
        streamFinishReason = null;
        streamBlockReason = null;
        hasStreamCandidate = false;
        return (httpPostStream ?? _defaultHttpPostStream)(
          uri,
          headers,
          payload,
          cancelToken: cancelToken,
          onSseData: (data) {
            final chunk = _tryDecodeMap(data);
            if (chunk == null) return;
            final promptFeedback = chunk['promptFeedback'];
            if (promptFeedback is Map &&
                promptFeedback['blockReason'] != null) {
              streamBlockReason = promptFeedback['blockReason'].toString();
            }
            final candidates = chunk['candidates'] as List?;
            if (candidates == null || candidates.isEmpty) return;
            hasStreamCandidate = true;
            final firstCandidate = candidates.first as Map?;
            final reason = firstCandidate?['finishReason']?.toString();
            if (reason != null && reason.isNotEmpty) {
              streamFinishReason = reason;
            }
            final content = firstCandidate?['content'] as Map?;
            final parts = content?['parts'] as List?;
            if (parts == null) return;
            for (final part in parts) {
              if (part is! Map || part['text'] is! String) continue;
              final text = part['text'] as String;
              if (part['thought'] == true) {
                thoughtBuffer.write(text);
                onThoughtUpdate?.call(thoughtBuffer.toString());
              } else {
                streamTextBuffer.write(text);
              }
            }
          },
        );
      },
      onSuccess: (response, elapsedMs) {
        AppLogger.info('Gemini 응답 수신 (${elapsedMs}ms, ${payloadKb}KB)');
        if (!useStreaming) {
          return _parseAnalysisResponse(response.body);
        }
        if (streamBlockReason != null) {
          throw GeminiApiException(
            '안전 정책($streamBlockReason)으로 인해 응답이 차단되었습니다',
            detailLog: 'Gemini SSE promptFeedback 차단: $streamBlockReason',
          );
        }
        if (!hasStreamCandidate && streamTextBuffer.isEmpty) {
          throw const GeminiApiException(
            'AI 응답을 해석할 수 없습니다',
            detailLog: 'Gemini SSE 응답에 candidates가 없습니다',
          );
        }
        return _parseStructuredJsonText(
          streamTextBuffer.toString(),
          finishReason: streamFinishReason,
          rawBodyForLog: streamTextBuffer.toString(),
        );
      },
      onHttpError: (code, status, message) {
        if (code == 400 || code == 401 || code == 403) {
          return GeminiApiException(
            'API 키 또는 요청 형식을 확인해 주세요 (HTTP $code)',
            statusCode: code,
            detailLog:
                'Gemini 분석 오류 ($code${status != null ? ' $status' : ''}): $message',
          );
        }
        if (code == 404) {
          return GeminiApiException(
            '운용 중이지 않거나 잘못된 모델명입니다',
            statusCode: code,
            detailLog:
                'Gemini 모델 오류 ($code): model=$normalizedModel / $message',
          );
        }
        return GeminiApiException(
          'AI 분석 실패 (HTTP $code)',
          statusCode: code,
          detailLog: 'Gemini 분석 오류 ($code): $message',
        );
      },
    );
  }

  bool _isOverloadedOrRateLimited(int code, String? errorStatus) {
    if (code == 429 || code == 503) return true;
    final status = (errorStatus ?? '').toUpperCase();
    return status == 'RESOURCE_EXHAUSTED' ||
        status == 'UNAVAILABLE' ||
        status == 'OVERLOADED';
  }

  Future<void> _cancellableDelay(
    Duration duration,
    AiCancelToken? cancelToken,
  ) async {
    if (cancelToken == null) {
      await Future<void>.delayed(duration);
      return;
    }
    if (cancelToken.isCancelled) {
      throw const AiCancelledException();
    }
    final completer = Completer<void>();
    late final Timer timer;
    VoidCallback? unsubscribe;
    timer = Timer(duration, () {
      unsubscribe?.call();
      if (!completer.isCompleted) completer.complete();
    });
    unsubscribe = cancelToken.onCancel(() {
      timer.cancel();
      if (!completer.isCompleted) {
        completer.completeError(const AiCancelledException());
      }
    });
    return completer.future;
  }

  String _buildSystemInstruction({
    required AiEstimationMode mode,
  }) {
    final modeRule = mode == AiEstimationMode.estimate
        ? '분량이나 조리법이 정확히 명시되지 않아도 일반적인 1인분(한국 식단 기준) 평균 영양성분을 바탕으로 모든 영양소 필드를 합리적으로 추정해 채워 넣으세요. 실제로 0에 가까운 성분이 아닌 이상, 모른다는 이유로 0을 채우지 마세요.'
        : '특정 영양소 수치가 애매하거나 확실하지 않을 때는 0으로 채우지 말고 해당 필드를 반드시 null로 비워 두세요.';

    return '''
당신은 한국 식단 전문 영양 분석 도우미입니다. 사용자가 입력한 음식 설명이나 사진을 분석해 반드시 지정된 JSON 스키마로만 응답하세요.
- 음식은 한 개 이상일 수 있으며, 여러 음식이 포함된 경우 foods 배열에 음식별로 각각 항목을 나누어 담으세요.
- 각 음식의 재료와 조리법에 맞게 음식별 고유한 영양소를 개별적으로 추정하세요. 서로 다른 음식에 동일한 영양소 수치를 복사해 넣지 마세요.
- 모든 음식은 영양학적 일관성을 지켜야 합니다: calories ≈ carbs*4 + protein*4 + fat*9, sugar <= carbs, saturatedFat + transFat <= fat.
- 사용자가 기존 입력된 음식의 수정이나 보완을 요청하는 답장을 보낸 경우, 최초 사용자 입력과 수정 요청을 반영한 전체 foods 배열을 반환하세요. 기존 목록에 비현실적이거나 누락된 수치가 있다면 그대로 복사하지 말고 올바르게 다시 계산하세요.
- $modeRule
- explanation에는 분석 근거, 가정한 분량, 안내 사항을 한국어로 1~3문장으로 간결하게 작성하세요.
- memo는 필요 시 간단한 1줄 메모를 넣고, 불필요하면 빈 문자열로 두세요.
''';
  }

  Map<String, dynamic> _buildResponseSchema({
    required AiEstimationMode mode,
  }) {
    final isEstimate = mode == AiEstimationMode.estimate;
    Map<String, dynamic> numberField(String description) => {
          'type': 'NUMBER',
          'nullable': !isEstimate,
          'description': description,
        };

    return {
      'type': 'OBJECT',
      'propertyOrdering': ['explanation', 'foods'],
      'properties': {
        'explanation': {
          'type': 'STRING',
          'description': '사용자에게 보여줄 간결한 분석 설명, 가정한 분량 및 안내',
        },
        'foods': {
          'type': 'ARRAY',
          'items': {
            'type': 'OBJECT',
            'propertyOrdering': [
              'name',
              'calories',
              'carbs',
              'sugar',
              'protein',
              'fat',
              'saturatedFat',
              'transFat',
              'sodium',
              'cholesterol',
              'memo',
            ],
            'properties': {
              'name': {'type': 'STRING', 'description': '음식 이름'},
              'calories':
                  numberField('총 열량 (kcal, carbs*4 + protein*4 + fat*9와 일관)'),
              'carbs': numberField('탄수화물 (g)'),
              'sugar': numberField('당류 (g, 탄수화물 이하)'),
              'protein': numberField('단백질 (g)'),
              'fat': numberField('지방 (g)'),
              'saturatedFat': numberField('포화지방 (g, 지방 이하)'),
              'transFat': numberField('트랜스지방 (g, 지방 이하)'),
              'sodium': numberField('나트륨 (mg)'),
              'cholesterol': numberField('콜레스테롤 (mg)'),
              'memo': {
                'type': 'STRING',
                'nullable': true,
                'description': '선택적 간단 메모',
              },
            },
            'required': isEstimate
                ? [
                    'name',
                    'calories',
                    'carbs',
                    'sugar',
                    'protein',
                    'fat',
                    'saturatedFat',
                    'transFat',
                    'sodium',
                    'cholesterol',
                  ]
                : ['name'],
          },
        },
      },
      'required': ['explanation', 'foods'],
    };
  }

  AiAnalysisResponse _parseAnalysisResponse(String responseBody) {
    final decoded = _tryDecodeMap(responseBody);
    final promptFeedback = decoded?['promptFeedback'];
    if (promptFeedback is Map && promptFeedback['blockReason'] != null) {
      final reason = promptFeedback['blockReason'].toString();
      throw GeminiApiException(
        '안전 정책($reason)으로 인해 응답이 차단되었습니다',
        detailLog: 'Gemini promptFeedback 차단: $responseBody',
      );
    }

    final candidates = decoded?['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      throw GeminiApiException(
        'AI 응답을 해석할 수 없습니다',
        detailLog: 'Gemini 응답에 candidates가 없습니다: $responseBody',
      );
    }

    final firstCandidate = candidates.first as Map?;
    final finishReason = firstCandidate?['finishReason']?.toString();
    final content = firstCandidate?['content'] as Map?;
    final parts = content?['parts'] as List?;
    final textBuffer = StringBuffer();
    if (parts != null) {
      for (final part in parts) {
        if (part is Map && part['text'] is String && part['thought'] != true) {
          textBuffer.write(part['text'] as String);
        }
      }
    }

    return _parseStructuredJsonText(
      textBuffer.toString(),
      finishReason: finishReason,
      rawBodyForLog: responseBody,
    );
  }

  AiAnalysisResponse _parseStructuredJsonText(
    String text, {
    String? finishReason,
    required String rawBodyForLog,
  }) {
    var rawText = text.trim();
    if (rawText.isEmpty && finishReason != null && finishReason != 'STOP') {
      throw GeminiApiException(
        'AI 응답이 중단되었습니다 ($finishReason)',
        detailLog: 'Gemini finishReason=$finishReason: $rawBodyForLog',
      );
    }
    if (rawText.startsWith('```')) {
      rawText = rawText
          .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }

    final jsonResult = _tryDecodeMap(rawText);
    if (jsonResult == null) {
      throw GeminiApiException(
        'AI 응답 JSON 형식이 올바르지 않습니다',
        detailLog: 'JSON 파싱 실패: $rawText',
      );
    }

    final explanation = (jsonResult['explanation'] ?? '').toString().trim();
    final rawFoods = (jsonResult['foods'] as List?) ?? const [];
    final nowMicros = DateTime.now().microsecondsSinceEpoch;
    final foods = <AiMealDraft>[];
    for (var i = 0; i < rawFoods.length; i++) {
      final item = rawFoods[i];
      if (item is Map<String, dynamic>) {
        foods.add(AiMealDraft.fromAiJson(item, 'ai_${nowMicros}_$i'));
      } else if (item is Map) {
        foods.add(
          AiMealDraft.fromAiJson(
            Map<String, dynamic>.from(item),
            'ai_${nowMicros}_$i',
          ),
        );
      }
    }

    return AiAnalysisResponse(
      explanation: explanation,
      foods: foods,
    );
  }

  Map<String, dynamic>? _tryDecodeMap(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }
}
