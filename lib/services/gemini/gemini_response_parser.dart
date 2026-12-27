import 'dart:convert';

import '../../models/ai_meal_models.dart';
import '../gemini_service.dart';

/// Gemini 응답(Unary JSON & SSE 청크) 파싱 및 에러 판별 유틸리티
abstract final class GeminiResponseParser {
  static Map<String, dynamic>? tryDecodeMap(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  static ({String? status, String message}) extractErrorInfo(
    String responseBody,
  ) {
    final errorMap = tryDecodeMap(responseBody);
    final errorObj = errorMap?['error'];
    final errorStatus = errorObj is Map ? errorObj['status']?.toString() : null;
    final errorMessage = errorObj is Map
        ? (errorObj['message']?.toString() ?? responseBody)
        : responseBody;
    return (status: errorStatus, message: errorMessage);
  }

  static String? extractBlockReason(Map<String, dynamic>? payload) {
    final promptFeedback = payload?['promptFeedback'];
    if (promptFeedback is Map && promptFeedback['blockReason'] != null) {
      return promptFeedback['blockReason'].toString();
    }
    return null;
  }

  static Map<dynamic, dynamic>? extractFirstCandidate(
    Map<String, dynamic>? payload,
  ) {
    final candidates = payload?['candidates'];
    if (candidates is! List || candidates.isEmpty) return null;
    final first = candidates.first;
    return first is Map ? first : null;
  }

  static List<dynamic>? extractParts(Map<dynamic, dynamic>? candidate) {
    final content = candidate?['content'];
    if (content is! Map) return null;
    final parts = content['parts'];
    return parts is List ? parts : null;
  }

  static void collectTextParts(
    Map<dynamic, dynamic>? candidate, {
    required StringBuffer answerBuffer,
    StringBuffer? thoughtBuffer,
    void Function(String thoughtText)? onThoughtUpdate,
  }) {
    final parts = extractParts(candidate);
    if (parts == null) return;
    for (final part in parts) {
      if (part is! Map || part['text'] is! String) continue;
      final text = part['text'] as String;
      if (part['thought'] == true) {
        if (thoughtBuffer != null) {
          thoughtBuffer.write(text);
          if (onThoughtUpdate != null) {
            onThoughtUpdate(thoughtBuffer.toString());
          }
        }
      } else {
        answerBuffer.write(text);
      }
    }
  }

  static List<String> extractSearchQueries(Map<dynamic, dynamic>? candidate) {
    final grounding =
        candidate?['groundingMetadata'] ?? candidate?['grounding_metadata'];
    if (grounding is! Map) return const [];
    final queries = grounding['webSearchQueries'];
    if (queries is List && queries.isNotEmpty) {
      final parsed = queries
          .map((q) => q.toString().trim())
          .where((q) => q.isNotEmpty)
          .toList();
      if (parsed.isNotEmpty) return parsed;
    }
    final chunks = grounding['groundingChunks'];
    if (chunks is List && chunks.isNotEmpty) {
      final titles = <String>[];
      for (final chunk in chunks) {
        if (chunk is Map && chunk['web'] is Map) {
          final title = ((chunk['web'] as Map)['title'] ?? '').toString().trim();
          if (title.isNotEmpty) titles.add(title);
        }
      }
      if (titles.isNotEmpty) return titles;
    }
    return const [];
  }

  static bool isGoogleSearchUnsupportedError(String? detailLog) {
    if (detailLog == null || detailLog.isEmpty) return false;
    final lower = detailLog.toLowerCase();
    if (lower.contains('googlesearch') ||
        lower.contains('google_search') ||
        lower.contains('google search') ||
        lower.contains('search grounding')) {
      return true;
    }
    return lower.contains('tool') &&
        (lower.contains('unsupported') || lower.contains('not supported'));
  }

  static bool isRateLimitExceeded(int code, String? errorStatus) {
    if (code == 429) return true;
    return (errorStatus ?? '').toUpperCase() == 'RESOURCE_EXHAUSTED';
  }

  static bool isServerOverloaded(int code, String? errorStatus) {
    if (code == 503) return true;
    final status = (errorStatus ?? '').toUpperCase();
    return status == 'UNAVAILABLE' || status == 'OVERLOADED';
  }

  static AiAnalysisResponse parseAnalysisResponse(
    String responseBody, {
    List<String> webSearchQueries = const [],
    AiWebSearchFallbackReason? webSearchFallbackReason,
  }) {
    final decoded = tryDecodeMap(responseBody);
    final blockReason = extractBlockReason(decoded);
    if (blockReason != null) {
      throw GeminiApiException(
        '안전 정책($blockReason)으로 인해 응답이 차단되었습니다',
        detailLog: 'Gemini promptFeedback 차단: $responseBody',
      );
    }

    final firstCandidate = extractFirstCandidate(decoded);
    if (firstCandidate == null) {
      throw GeminiApiException(
        'AI 응답을 해석할 수 없습니다',
        detailLog: 'Gemini 응답에 candidates가 없습니다: $responseBody',
      );
    }

    final finishReason = firstCandidate['finishReason']?.toString();
    final textBuffer = StringBuffer();
    collectTextParts(firstCandidate, answerBuffer: textBuffer);

    return parseStructuredJsonText(
      textBuffer.toString(),
      finishReason: finishReason,
      rawBodyForLog: responseBody,
      webSearchQueries: webSearchQueries,
      webSearchFallbackReason: webSearchFallbackReason,
    );
  }

  static AiAnalysisResponse parseStructuredJsonText(
    String text, {
    String? finishReason,
    required String rawBodyForLog,
    List<String> webSearchQueries = const [],
    AiWebSearchFallbackReason? webSearchFallbackReason,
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

    var jsonResult = tryDecodeMap(rawText);
    if (jsonResult == null) {
      final start = rawText.indexOf('{');
      final end = rawText.lastIndexOf('}');
      if (start >= 0 && end > start) {
        jsonResult = tryDecodeMap(rawText.substring(start, end + 1));
      }
    }
    if (jsonResult == null) {
      if (finishReason == 'MAX_TOKENS') {
        throw GeminiApiException(
          'AI 응답이 길이 제한으로 잘렸습니다. 음식 수를 줄여 다시 시도해 주세요',
          detailLog: 'Gemini MAX_TOKENS JSON 잘림: $rawText',
        );
      }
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
      webSearchQueries: webSearchQueries,
      webSearchFallbackReason: webSearchFallbackReason,
    );
  }
}
