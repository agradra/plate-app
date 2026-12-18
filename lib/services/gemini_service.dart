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

/// Gemini REST API 연결 검증, Files API 업로드, 구조화 식단 분석 서비스
class GeminiService {
  const GeminiService({
    this.httpGet,
    this.httpPost,
    this.httpPostBytes,
    this.retryDelay = const Duration(seconds: 2),
    this.maxOverloadRetries = 10,
  });

  final GeminiHttpGet? httpGet;
  final GeminiHttpPost? httpPost;
  final GeminiHttpPostBytes? httpPostBytes;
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
  }) async {
    final trimmedKey = apiKey.trim();
    final normalizedModel = _normalizeModel(model);

    if (trimmedKey.isEmpty) {
      throw const GeminiApiException('설정 탭에서 Gemini API 키를 먼저 입력해 주세요');
    }
    if (normalizedModel.isEmpty) {
      throw const GeminiApiException('설정 탭에서 Gemini 모델명을 입력해 주세요');
    }

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/'
      '${Uri.encodeComponent(normalizedModel)}:generateContent'
      '?key=${Uri.encodeQueryComponent(trimmedKey)}',
    );

    final systemInstruction = _buildSystemInstruction(mode: mode);

    final generationConfig = <String, dynamic>{
      'responseMimeType': 'application/json',
      'responseSchema': _buildResponseSchema(),
    };
    if (thinkingConfig != null && thinkingConfig.isNotEmpty) {
      generationConfig['thinkingConfig'] = thinkingConfig;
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

    return _executeWithOverloadRetry<AiAnalysisResponse>(
      operationLabel: '분석',
      apiKeyForRedaction: trimmedKey,
      payloadKb: payloadKb,
      cancelToken: cancelToken,
      onOverloadedRetry: onOverloadedRetry,
      timeoutUserMessage: '응답 시간이 초과되었습니다. 다시 시도해 주세요',
      networkUserMessage: '네트워크 오류가 발생했습니다',
      send: () => (httpPost ?? _defaultHttpPost)(
        uri,
        headers,
        payload,
        cancelToken: cancelToken,
      ),
      onSuccess: (response, elapsedMs) {
        AppLogger.info('Gemini 응답 수신 (${elapsedMs}ms, ${payloadKb}KB)');
        return _parseAnalysisResponse(response.body);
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
        ? '특정 영양소 수치가 애매하거나 사진/설명으로 정확히 알기 어려울 때도 일반적인 평균치를 합리적으로 추정해 채워 넣으세요.'
        : '특정 영양소 수치가 애매하거나 확실하지 않을 때는 추측하지 말고 해당 필드를 반드시 null로 비워 두세요.';

    return '''
당신은 식단 영양 분석 도우미입니다. 사용자가 입력한 음식 설명이나 사진을 분석해 반드시 지정된 JSON 스키마로만 응답하세요.
- 음식은 한 개 이상일 수 있으며, 여러 음식이 포함된 경우 foods 배열에 음식별로 각각 항목을 나누어 담으세요.
- 사용자가 기존 입력된 음식의 수정이나 보완을 요청하는 답장을 보낸 경우, 기존 foods 배열을 바탕으로 수정이 반영된 전체 foods 배열을 다시 반환하세요.
- $modeRule
- explanation에는 분석 근거, 가정한 분량, 안내 사항을 한국어로 1~3문장으로 간결하게 작성하세요.
- memo는 필요 시 간단한 1줄 메모를 넣고, 불필요하면 빈 문자열로 두세요.
''';
  }

  Map<String, dynamic> _buildResponseSchema() {
    Map<String, dynamic> nullableNumber(String description) => {
          'type': 'NUMBER',
          'nullable': true,
          'description': description,
        };

    return {
      'type': 'OBJECT',
      'properties': {
        'explanation': {
          'type': 'STRING',
          'description': '사용자에게 보여줄 간결한 분석 설명 및 안내',
        },
        'foods': {
          'type': 'ARRAY',
          'items': {
            'type': 'OBJECT',
            'properties': {
              'name': {'type': 'STRING', 'description': '음식 이름'},
              'calories': nullableNumber('총 열량 (kcal)'),
              'carbs': nullableNumber('탄수화물 (g)'),
              'sugar': nullableNumber('당류 (g)'),
              'protein': nullableNumber('단백질 (g)'),
              'fat': nullableNumber('지방 (g)'),
              'saturatedFat': nullableNumber('포화지방 (g)'),
              'transFat': nullableNumber('트랜스지방 (g)'),
              'sodium': nullableNumber('나트륨 (mg)'),
              'cholesterol': nullableNumber('콜레스테롤 (mg)'),
              'memo': {
                'type': 'STRING',
                'nullable': true,
                'description': '선택적 간단 메모',
              },
            },
            'required': ['name'],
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

    var rawText = textBuffer.toString().trim();
    if (rawText.isEmpty && finishReason != null && finishReason != 'STOP') {
      throw GeminiApiException(
        'AI 응답이 중단되었습니다 ($finishReason)',
        detailLog: 'Gemini finishReason=$finishReason: $responseBody',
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
