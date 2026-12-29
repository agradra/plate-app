import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/ai_meal_models.dart';
import 'app_logger.dart';
import 'gemini/gemini_http_transport.dart';
import 'gemini/gemini_prompts.dart';
import 'gemini/gemini_response_parser.dart';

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

typedef GeminiHttpGet = Future<GeminiHttpResponse> Function(
  Uri uri, {
  Map<String, String> headers,
});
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
  });

  final GeminiHttpGet? httpGet;
  final GeminiHttpPost? httpPost;
  final GeminiHttpPostBytes? httpPostBytes;
  final GeminiHttpPostStream? httpPostStream;

  bool get supportsFileUpload =>
      httpPostBytes != null || (httpPost == null && httpPostStream == null);

  String _normalizeModel(String model) {
    final trimmed = model.trim();
    if (trimmed.toLowerCase().startsWith('models/')) {
      return trimmed.substring('models/'.length);
    }
    return trimmed;
  }

  String _redactApiKey(String text, String apiKey) {
    final redacted = AppLogger.redactSecrets(text);
    if (apiKey.isEmpty) return redacted;
    return redacted.replaceAll(apiKey, '***');
  }

  Map<String, String> _postHeaders(
    String apiKey, {
    String contentType = 'application/json',
  }) {
    return <String, String>{
      'Content-Type': contentType,
      'x-goog-api-key': apiKey,
    };
  }

  Uri _unaryUri(String normalizedModel) => Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/'
        '${Uri.encodeComponent(normalizedModel)}:generateContent',
      );

  Uri _streamUri(String normalizedModel) => Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/'
        '${Uri.encodeComponent(normalizedModel)}:streamGenerateContent?alt=sse',
      );

  /// API 키 유효성만 단독 검증 (`GET /v1beta/models?pageSize=1`)
  Future<GeminiTestResult> testApiKey({
    required String apiKey,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      return const GeminiTestResult(
        status: GeminiTestStatus.invalidApiKey,
        shortMessage: 'API 키를 입력해 주세요',
        detailLog: 'Gemini API 키 테스트 실패: API 키가 비어 있습니다.',
      );
    }

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models?pageSize=1',
    );

    try {
      final response = await (httpGet ?? GeminiHttpTransport.defaultHttpGet)(
        uri,
        headers: {'x-goog-api-key': trimmedKey},
      );
      final code = response.statusCode;
      final safeBody = _redactApiKey(
        AppLogger.formatJsonForLog(response.body),
        trimmedKey,
      );

      if (code == 200) {
        AppLogger.info(
          'Gemini API 키 테스트 HTTP $code',
          detail: 'GET ${_redactApiKey('$uri', trimmedKey)}\n$safeBody',
        );
        return const GeminiTestResult(
          status: GeminiTestStatus.valid,
          statusCode: 200,
          shortMessage: '유효한 API 키입니다',
          detailLog: 'Gemini API 키 확인 성공 (HTTP 200)',
        );
      }

      final err = GeminiResponseParser.extractErrorInfo(response.body);
      AppLogger.warning(
        'Gemini API 키 테스트 HTTP $code${err.status != null ? ' ${err.status}' : ''}',
        detail: 'GET ${_redactApiKey('$uri', trimmedKey)}\n$safeBody',
      );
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

      return GeminiTestResult(
        status: GeminiTestStatus.error,
        statusCode: code,
        shortMessage: 'API 키 확인 실패 (HTTP $code)',
        detailLog:
            'Gemini API 키 확인 오류 ($code): ${_redactApiKey(err.message, trimmedKey)}',
      );
    } on TimeoutException catch (e) {
      return GeminiTestResult(
        status: GeminiTestStatus.error,
        shortMessage: 'API 키 확인 시간이 초과되었습니다',
        detailLog: 'Gemini API 키 테스트 타임아웃: $e',
      );
    } catch (e) {
      return GeminiTestResult(
        status: GeminiTestStatus.error,
        shortMessage: '네트워크 오류가 발생했습니다',
        detailLog:
            'Gemini API 키 테스트 예외: ${_redactApiKey(e.toString(), trimmedKey)}',
      );
    }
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
      '${Uri.encodeComponent(normalizedModel)}',
    );

    try {
      final response = await (httpGet ?? GeminiHttpTransport.defaultHttpGet)(
        uri,
        headers: {'x-goog-api-key': trimmedKey},
      );
      final code = response.statusCode;
      final safeBody = _redactApiKey(
        AppLogger.formatJsonForLog(response.body),
        trimmedKey,
      );

      if (code == 200) {
        AppLogger.info(
          'Gemini 연결 테스트 HTTP $code ($normalizedModel)',
          detail: 'GET ${_redactApiKey('$uri', trimmedKey)}\n$safeBody',
        );
        final decoded = GeminiResponseParser.tryDecodeMap(response.body);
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

      final err = GeminiResponseParser.extractErrorInfo(response.body);
      AppLogger.warning(
        'Gemini 연결 테스트 HTTP $code${err.status != null ? ' ${err.status}' : ''} ($normalizedModel)',
        detail: 'GET ${_redactApiKey('$uri', trimmedKey)}\n$safeBody',
      );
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

  /// HTTP 요청 단일 실행 + 429 한도 초과/503 서버 혼잡 즉시 오류 반환 래퍼
  Future<T> _executeRequest<T>({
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
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      throw const AiCancelledException();
    }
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

      final err = GeminiResponseParser.extractErrorInfo(response.body);
      final safeMsg = _redactApiKey(err.message, apiKeyForRedaction);
      final formattedBody = _redactApiKey(
        AppLogger.formatJsonForLog(response.body),
        apiKeyForRedaction,
      );
      final statusSuffix = err.status != null ? ' ${err.status}' : '';

      if (GeminiResponseParser.isRateLimitExceeded(code, err.status)) {
        AppLogger.warning(
          'Gemini $operationLabel 요청 한도 초과 (HTTP $code$statusSuffix)',
          detail: formattedBody,
        );
        throw GeminiApiException(
          'API 요청 한도에 도달했습니다. 잠시 후 다시 시도해 주세요',
          statusCode: 429,
          detailLog:
              'Gemini $operationLabel 한도 초과 ($code$statusSuffix): $safeMsg',
        );
      }

      if (GeminiResponseParser.isServerOverloaded(code, err.status)) {
        AppLogger.warning(
          'Gemini $operationLabel 서버 혼잡 (HTTP $code$statusSuffix)',
          detail: formattedBody,
        );
        throw GeminiApiException(
          '현재 서버 사용량이 많아 요청을 처리할 수 없습니다. 잠시 후 다시 시도해 주세요',
          statusCode: code,
          detailLog:
              'Gemini $operationLabel 서버 혼잡 ($code$statusSuffix): $safeMsg',
        );
      }

      AppLogger.error(
        'Gemini $operationLabel HTTP $code$statusSuffix 오류',
        detail: formattedBody,
      );
      throw onHttpError(code, err.status, safeMsg);
    } on AiCancelledException {
      rethrow;
    } on GeminiApiException {
      rethrow;
    } on TimeoutException catch (e) {
      if (cancelToken?.isCancelled ?? false) {
        throw const AiCancelledException();
      }
      final detailMsg = _redactApiKey('$e', apiKeyForRedaction);
      AppLogger.error(
        'Gemini $operationLabel 타임아웃 (${sw.elapsedMilliseconds}ms, ${payloadKb}KB)',
        detail: detailMsg,
      );
      throw GeminiApiException(
        timeoutUserMessage,
        detailLog:
            'Gemini $operationLabel 타임아웃 (${sw.elapsedMilliseconds}ms, ${payloadKb}KB): '
            '$detailMsg',
      );
    } catch (e) {
      if (cancelToken?.isCancelled ?? false) {
        throw const AiCancelledException();
      }
      final detailMsg = _redactApiKey('$e', apiKeyForRedaction);
      AppLogger.error(
        'Gemini $operationLabel 네트워크/예외 (${sw.elapsedMilliseconds}ms, ${payloadKb}KB)',
        detail: detailMsg,
      );
      throw GeminiApiException(
        networkUserMessage,
        detailLog:
            'Gemini $operationLabel 예외 (${sw.elapsedMilliseconds}ms, ${payloadKb}KB): '
            '$detailMsg',
      );
    }
  }

  Future<GeminiUploadedFile> uploadFile({
    required String apiKey,
    required Uint8List bytes,
    required String mimeType,
    AiCancelToken? cancelToken,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      throw const GeminiApiException('설정 탭에서 Gemini API 키를 먼저 입력해 주세요');
    }

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/upload/v1beta/files?uploadType=media',
    );
    final headers = _postHeaders(trimmedKey, contentType: mimeType);
    final sizeKb = (bytes.length / 1024).toStringAsFixed(1);

    return _executeRequest<GeminiUploadedFile>(
      operationLabel: '파일 업로드',
      apiKeyForRedaction: trimmedKey,
      payloadKb: sizeKb,
      cancelToken: cancelToken,
      timeoutUserMessage: '파일 업로드 시간이 초과되었습니다. 다시 시도해 주세요',
      networkUserMessage: '파일 업로드 중 네트워크 오류가 발생했습니다',
      send: () => (httpPostBytes ?? GeminiHttpTransport.defaultHttpPostBytes)(
        uri,
        headers,
        bytes,
        cancelToken: cancelToken,
      ),
      onSuccess: (response, elapsedMs) {
        final decoded = GeminiResponseParser.tryDecodeMap(response.body);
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
          'Gemini 파일 업로드 완료 (HTTP ${response.statusCode}, ${elapsedMs}ms, ${sizeKb}KB, uri=$fileUri)',
          detail: _redactApiKey(
            AppLogger.formatJsonForLog(response.body),
            trimmedKey,
          ),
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
    void Function(String thoughtText)? onThoughtUpdate,
    VoidCallback? onWebSearchStarted,
    ValueChanged<List<String>>? onWebSearchUpdate,
    VoidCallback? onWebSearchFinished,
    bool enableGoogleSearch = false,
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
    final thinkingBase = (thinkingConfig != null && thinkingConfig.isNotEmpty)
        ? Map<String, dynamic>.from(thinkingConfig)
        : null;
    if (thinkingBase != null &&
        useStreaming &&
        thinkingBase['thinkingBudget'] != 0) {
      thinkingBase['includeThoughts'] = true;
    }

    if (enableGoogleSearch) {
      onWebSearchStarted?.call();
      final searchResult = await _runWebSearchStep(
        apiKey: trimmedKey,
        normalizedModel: normalizedModel,
        contents: contents,
        thinkingBase: thinkingBase,
        cancelToken: cancelToken,
        onThoughtUpdate: onThoughtUpdate,
        onWebSearchUpdate: onWebSearchUpdate,
        onWebSearchFinished: onWebSearchFinished,
      );
      final usedWebSearch = searchResult.fallbackReason == null &&
          (searchResult.text.isNotEmpty || searchResult.queries.isNotEmpty);
      return _runStructuredAnalysis(
        apiKey: trimmedKey,
        normalizedModel: normalizedModel,
        contents: contents,
        mode: mode,
        thinkingBase: thinkingBase,
        useStreaming: useStreaming,
        referenceText: searchResult.text,
        webSearchQueries: searchResult.queries,
        usedWebSearch: usedWebSearch,
        webSearchFallbackReason: searchResult.fallbackReason,
        cancelToken: cancelToken,
        onThoughtUpdate: onThoughtUpdate,
      );
    }

    return _runStructuredAnalysis(
      apiKey: trimmedKey,
      normalizedModel: normalizedModel,
      contents: contents,
      mode: mode,
      thinkingBase: thinkingBase,
      useStreaming: useStreaming,
      cancelToken: cancelToken,
      onThoughtUpdate: onThoughtUpdate,
    );
  }

  Future<
      ({
        String text,
        List<String> queries,
        AiWebSearchFallbackReason? fallbackReason,
      })> _runWebSearchStep({
    required String apiKey,
    required String normalizedModel,
    required List<Map<String, dynamic>> contents,
    Map<String, dynamic>? thinkingBase,
    AiCancelToken? cancelToken,
    void Function(String thoughtText)? onThoughtUpdate,
    ValueChanged<List<String>>? onWebSearchUpdate,
    VoidCallback? onWebSearchFinished,
  }) async {
    final useStream = httpPostStream != null || httpPost == null;
    final searchPayloadMap = <String, dynamic>{
      'systemInstruction': {
        'parts': [
          {'text': GeminiPrompts.webSearchInstruction},
        ],
      },
      'contents': contents,
      'tools': const [
        <String, dynamic>{'google_search': <String, dynamic>{}},
      ],
      if (useStream && thinkingBase != null && thinkingBase.isNotEmpty)
        'generationConfig': {
          'thinkingConfig': thinkingBase,
        },
    };
    final searchPayload = jsonEncode(searchPayloadMap);
    final payloadKb =
        (utf8.encode(searchPayload).length / 1024).toStringAsFixed(1);
    final headers = _postHeaders(apiKey);
    final searchUri = useStream
        ? _streamUri(normalizedModel)
        : _unaryUri(normalizedModel);

    AppLogger.info(
      'Gemini 웹검색 요청 ($normalizedModel, 페이로드: ${payloadKb}KB)',
      detail: 'POST $searchUri\n${AppLogger.formatObjectForLog(searchPayloadMap)}',
    );

    final streamTextBuffer = StringBuffer();
    final streamThoughtBuffer = StringBuffer();
    final streamSearchQueries = <String>{};
    Object? lastStreamGrounding;
    String? streamBlockReason;
    var hasStreamCandidate = false;

    try {
      return await _executeRequest<
          ({
            String text,
            List<String> queries,
            AiWebSearchFallbackReason? fallbackReason,
          })>(
        operationLabel: '웹검색',
        apiKeyForRedaction: apiKey,
        payloadKb: payloadKb,
        cancelToken: cancelToken,
        timeoutUserMessage: '웹 검색 응답 시간이 초과되었습니다. 다시 시도해 주세요',
        networkUserMessage: '웹 검색 중 네트워크 오류가 발생했습니다',
        send: () {
          if (!useStream) {
            return (httpPost ?? GeminiHttpTransport.defaultHttpPost)(
              searchUri,
              headers,
              searchPayload,
              cancelToken: cancelToken,
            );
          }
          streamTextBuffer.clear();
          streamThoughtBuffer.clear();
          streamSearchQueries.clear();
          lastStreamGrounding = null;
          streamBlockReason = null;
          hasStreamCandidate = false;
          return (httpPostStream ?? GeminiHttpTransport.defaultHttpPostStream)(
            searchUri,
            headers,
            searchPayload,
            cancelToken: cancelToken,
            onSseData: (data) {
              final chunk = GeminiResponseParser.tryDecodeMap(data);
              if (chunk == null) return;
              final blockReason =
                  GeminiResponseParser.extractBlockReason(chunk);
              if (blockReason != null) {
                streamBlockReason = blockReason;
              }
              final firstCandidate =
                  GeminiResponseParser.extractFirstCandidate(chunk);
              if (firstCandidate == null) return;
              hasStreamCandidate = true;
              final grounding = firstCandidate['groundingMetadata'] ??
                  firstCandidate['grounding_metadata'];
              if (grounding != null) {
                lastStreamGrounding = grounding;
              }
              final prevCount = streamSearchQueries.length;
              streamSearchQueries.addAll(
                GeminiResponseParser.extractSearchQueries(firstCandidate),
              );
              if (streamSearchQueries.length != prevCount) {
                onWebSearchUpdate?.call(List.unmodifiable(streamSearchQueries));
              }
              final prevTextLen = streamTextBuffer.length;
              GeminiResponseParser.collectTextParts(
                firstCandidate,
                answerBuffer: streamTextBuffer,
                thoughtBuffer: streamThoughtBuffer,
                onThoughtUpdate: onThoughtUpdate,
              );
              if (streamThoughtBuffer.isEmpty &&
                  streamTextBuffer.length > prevTextLen &&
                  onThoughtUpdate != null) {
                onThoughtUpdate(streamTextBuffer.toString());
              }
            },
          );
        },
        onSuccess: (response, elapsedMs) {
          if (useStream) {
            if (streamBlockReason != null) {
              throw GeminiApiException(
                '안전 정책($streamBlockReason)으로 인해 응답이 차단되었습니다',
                detailLog: 'Gemini 웹검색 SSE 차단: $streamBlockReason',
              );
            }
            if (!hasStreamCandidate && streamTextBuffer.isEmpty) {
              return (
                text: '',
                queries: const <String>[],
                fallbackReason: null,
              );
            }
            final queries = List<String>.unmodifiable(streamSearchQueries);
            final summaryText = streamTextBuffer.toString().trim();
            final detailParts = <String>[
              if (summaryText.isNotEmpty) '[응답 텍스트]\n$summaryText',
              if (lastStreamGrounding != null)
                '[groundingMetadata]\n${AppLogger.formatObjectForLog(lastStreamGrounding)}',
            ];
            AppLogger.info(
              'Gemini 웹검색 완료 (HTTP ${response.statusCode}, ${elapsedMs}ms, ${payloadKb}KB, ${queries.isEmpty ? '검색어 미반환' : '검색어: ${queries.join(', ')}'})',
              detail: detailParts.isEmpty ? null : detailParts.join('\n\n'),
            );
            return (
              text: summaryText,
              queries: queries,
              fallbackReason: null,
            );
          }

          final decoded = GeminiResponseParser.tryDecodeMap(response.body);
          final blockReason = GeminiResponseParser.extractBlockReason(decoded);
          if (blockReason != null) {
            throw GeminiApiException(
              '안전 정책($blockReason)으로 인해 응답이 차단되었습니다',
              detailLog: 'Gemini 웹검색 promptFeedback 차단: ${response.body}',
            );
          }
          final firstCandidate =
              GeminiResponseParser.extractFirstCandidate(decoded);
          final queries = List<String>.unmodifiable(
            GeminiResponseParser.extractSearchQueries(firstCandidate),
          );
          if (queries.isNotEmpty) {
            onWebSearchUpdate?.call(queries);
          }
          final textBuffer = StringBuffer();
          GeminiResponseParser.collectTextParts(
            firstCandidate,
            answerBuffer: textBuffer,
          );
          final summaryText = textBuffer.toString().trim();
          final grounding = firstCandidate?['groundingMetadata'] ??
              firstCandidate?['grounding_metadata'];
          final detailParts = <String>[
            if (summaryText.isNotEmpty) '[응답 텍스트]\n$summaryText',
            if (grounding != null)
              '[groundingMetadata]\n${AppLogger.formatObjectForLog(grounding)}'
            else
              '[응답 원문]\n${_redactApiKey(AppLogger.formatObjectForLog(decoded ?? response.body), apiKey)}',
          ];
          AppLogger.info(
            'Gemini 웹검색 완료 (HTTP ${response.statusCode}, ${elapsedMs}ms, ${payloadKb}KB, ${queries.isEmpty ? '검색어 미반환' : '검색어: ${queries.join(', ')}'})',
            detail: detailParts.join('\n\n'),
          );
          return (
            text: summaryText,
            queries: queries,
            fallbackReason: null,
          );
        },
        onHttpError: (code, status, message) =>
            GeminiHttpTransport.mapStandardHttpError(
          operationLabel: '웹검색',
          normalizedModel: normalizedModel,
          fallbackLabel: '웹 검색 실패',
          statusCode: code,
          errorStatus: status,
          safeMessage: message,
        ),
      );
    } on GeminiApiException catch (e) {
      if (e.statusCode == 400 &&
          GeminiResponseParser.isGoogleSearchUnsupportedError(e.detailLog)) {
        AppLogger.warning(
          '모델($normalizedModel)이 웹 검색을 지원하지 않아 웹 검색 없이 분석합니다',
        );
        return (
          text: '',
          queries: const <String>[],
          fallbackReason: AiWebSearchFallbackReason.modelUnsupported,
        );
      }
      if (e.statusCode == 429) {
        // 웹 검색 429는 일단 일반 분석을 시도해 보고, 일반 분석까지 429면 거기서 한도 초과 오류로 중단
        AppLogger.warning(
          '무료 등급 API 키 제한으로 웹 검색을 사용할 수 없어 일반 분석을 시도합니다',
        );
        return (
          text: '',
          queries: const <String>[],
          fallbackReason: AiWebSearchFallbackReason.freeTierBlocked,
        );
      }
      rethrow;
    } finally {
      onWebSearchFinished?.call();
    }
  }

  Future<AiAnalysisResponse> _runStructuredAnalysis({
    required String apiKey,
    required String normalizedModel,
    required List<Map<String, dynamic>> contents,
    required AiEstimationMode mode,
    required Map<String, dynamic>? thinkingBase,
    required bool useStreaming,
    String referenceText = '',
    List<String> webSearchQueries = const [],
    bool usedWebSearch = false,
    AiWebSearchFallbackReason? webSearchFallbackReason,
    AiCancelToken? cancelToken,
    void Function(String thoughtText)? onThoughtUpdate,
  }) {
    final uri = useStreaming
        ? _streamUri(normalizedModel)
        : _unaryUri(normalizedModel);
    final systemInstruction = GeminiPrompts.buildSystemInstruction(mode: mode);
    final generationConfig = <String, dynamic>{
      'responseMimeType': 'application/json',
      'responseSchema': GeminiPrompts.buildResponseSchema(mode: mode),
      'thinkingConfig': ?thinkingBase,
    };
    final effectiveContents = GeminiPrompts.appendReferenceContextToContents(
      contents,
      referenceText,
    );
    final payloadMap = <String, dynamic>{
      'systemInstruction': {
        'parts': [
          {'text': systemInstruction},
        ],
      },
      'contents': effectiveContents,
      'generationConfig': generationConfig,
    };
    final payload = jsonEncode(payloadMap);

    final payloadKb = (utf8.encode(payload).length / 1024).toStringAsFixed(1);
    final headers = _postHeaders(apiKey);

    final thoughtBuffer = StringBuffer();
    final streamTextBuffer = StringBuffer();
    String? streamFinishReason;
    String? streamBlockReason;
    var hasStreamCandidate = false;

    AppLogger.info(
      'Gemini 요청 시작 ($normalizedModel, 모드: $mode, 스트리밍: $useStreaming, 웹검색: ${usedWebSearch || webSearchQueries.isNotEmpty}, 페이로드: ${payloadKb}KB)',
      detail: 'POST $uri\n${AppLogger.formatObjectForLog(payloadMap)}',
    );

    return _executeRequest<AiAnalysisResponse>(
      operationLabel: '분석',
      apiKeyForRedaction: apiKey,
      payloadKb: payloadKb,
      cancelToken: cancelToken,
      timeoutUserMessage: '응답 시간이 초과되었습니다. 다시 시도해 주세요',
      networkUserMessage: '네트워크 오류가 발생했습니다',
      send: () {
        if (!useStreaming) {
          return (httpPost ?? GeminiHttpTransport.defaultHttpPost)(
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
        return (httpPostStream ?? GeminiHttpTransport.defaultHttpPostStream)(
          uri,
          headers,
          payload,
          cancelToken: cancelToken,
          onSseData: (data) {
            final chunk = GeminiResponseParser.tryDecodeMap(data);
            if (chunk == null) return;
            final blockReason = GeminiResponseParser.extractBlockReason(chunk);
            if (blockReason != null) {
              streamBlockReason = blockReason;
            }
            final firstCandidate =
                GeminiResponseParser.extractFirstCandidate(chunk);
            if (firstCandidate == null) return;
            hasStreamCandidate = true;
            final reason = firstCandidate['finishReason']?.toString();
            if (reason != null && reason.isNotEmpty) {
              streamFinishReason = reason;
            }
            GeminiResponseParser.collectTextParts(
              firstCandidate,
              answerBuffer: streamTextBuffer,
              thoughtBuffer: thoughtBuffer,
              onThoughtUpdate: onThoughtUpdate,
            );
          },
        );
      },
      onSuccess: (response, elapsedMs) {
        final searchSummary = webSearchQueries.isEmpty
            ? '웹검색: 미사용'
            : '웹검색: 사용 (${webSearchQueries.join(', ')})';
        if (!useStreaming) {
          AppLogger.info(
            'Gemini 응답 수신 (HTTP ${response.statusCode}, ${elapsedMs}ms, ${payloadKb}KB, $searchSummary)',
            detail: _redactApiKey(
              AppLogger.formatJsonForLog(response.body),
              apiKey,
            ),
          );
          return GeminiResponseParser.parseAnalysisResponse(
            response.body,
            webSearchQueries: webSearchQueries,
            webSearchFallbackReason: webSearchFallbackReason,
          );
        }
        final thoughtText = thoughtBuffer.toString().trim();
        final answerText = streamTextBuffer.toString();
        final finishLabel = streamFinishReason != null
            ? ', finishReason: $streamFinishReason'
            : '';
        final detailParts = <String>[
          if (thoughtText.isNotEmpty) '[생각 요약]\n$thoughtText',
          if (answerText.trim().isNotEmpty)
            '[응답 JSON]\n${AppLogger.formatJsonForLog(answerText)}',
        ];
        AppLogger.info(
          'Gemini 응답 수신 (HTTP ${response.statusCode}, ${elapsedMs}ms, ${payloadKb}KB, $searchSummary$finishLabel)',
          detail: detailParts.isEmpty ? null : detailParts.join('\n\n'),
        );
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
        return GeminiResponseParser.parseStructuredJsonText(
          answerText,
          finishReason: streamFinishReason,
          rawBodyForLog: answerText,
          webSearchQueries: webSearchQueries,
          webSearchFallbackReason: webSearchFallbackReason,
        );
      },
      onHttpError: (code, status, message) =>
          GeminiHttpTransport.mapStandardHttpError(
        operationLabel: '분석',
        normalizedModel: normalizedModel,
        fallbackLabel: 'AI 분석 실패',
        statusCode: code,
        errorStatus: status,
        safeMessage: message,
      ),
    );
  }
}
