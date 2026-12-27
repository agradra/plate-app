import 'dart:convert';

import 'package:flutter/services.dart';

import 'meal_nutrition.dart';

/// 불확실한 영양소 값 처리 모드
enum AiEstimationMode {
  estimate(label: '예측값 채우기'),
  leaveBlank(label: '불확실 시 비워두기');

  const AiEstimationMode({required this.label});
  final String label;
}

/// 모델별 생각 깊이 파라미터 방식
enum GeminiThinkingParameterType {
  none,
  level,
  budget,
}

class GeminiThinkingOption {
  const GeminiThinkingOption({
    required this.id,
    required this.label,
    this.levelValue,
    this.budgetValue,
  });

  final String id;
  final String label;
  final String? levelValue;
  final int? budgetValue;

  factory GeminiThinkingOption.fromJson(Map<String, dynamic> json) {
    return GeminiThinkingOption(
      id: (json['id'] ?? '').toString().trim(),
      label: (json['label'] ?? '').toString().trim(),
      levelValue: json['levelValue']?.toString(),
      budgetValue: (json['budgetValue'] as num?)?.toInt(),
    );
  }
}

/// 현재 선택된 Gemini 모델이 지원하는 생각 깊이 프로필
class GeminiThinkingProfile {
  const GeminiThinkingProfile({
    required this.type,
    required this.options,
    required this.defaultOptionId,
  });

  final GeminiThinkingParameterType type;
  final List<GeminiThinkingOption> options;
  final String defaultOptionId;

  factory GeminiThinkingProfile.fromJson(Map<String, dynamic> json) {
    final rawType = (json['thinkingType'] ?? 'none').toString().trim();
    final type = GeminiThinkingParameterType.values.firstWhere(
      (t) => t.name == rawType,
      orElse: () => GeminiThinkingParameterType.none,
    );
    final rawOptions = (json['thinkingOptions'] as List?) ?? const [];
    final options = <GeminiThinkingOption>[
      for (final item in rawOptions)
        if (item is Map)
          GeminiThinkingOption.fromJson(Map<String, dynamic>.from(item)),
    ];
    final defaultId = (json['defaultThinkingId'] ?? '').toString().trim();
    return GeminiThinkingProfile(
      type: type,
      options: List.unmodifiable(options),
      defaultOptionId:
          defaultId.isNotEmpty ? defaultId : (options.isNotEmpty ? options.first.id : ''),
    );
  }

  static GeminiThinkingProfile forModel(
    String modelName, {
    bool? apiThinkingSupported,
  }) {
    if (apiThinkingSupported == false) {
      return const GeminiThinkingProfile(
        type: GeminiThinkingParameterType.none,
        options: [],
        defaultOptionId: '',
      );
    }

    final normalized = GeminiModelCatalog.normalizeModelId(modelName);

    if (normalized.contains('gemini-4') ||
        normalized.contains('hydrogen') ||
        normalized.contains('helium')) {
      return const GeminiThinkingProfile(
        type: GeminiThinkingParameterType.level,
        options: [
          GeminiThinkingOption(id: 'low', label: '낮음', levelValue: 'low'),
          GeminiThinkingOption(
              id: 'medium', label: '중간', levelValue: 'medium'),
          GeminiThinkingOption(id: 'high', label: '높음', levelValue: 'high'),
          GeminiThinkingOption(id: 'xhigh', label: '최대', levelValue: 'xhigh'),
        ],
        defaultOptionId: 'medium',
      );
    }

    if (normalized.contains('gemini-3')) {
      if (normalized.contains('pro')) {
        return const GeminiThinkingProfile(
          type: GeminiThinkingParameterType.level,
          options: [
            GeminiThinkingOption(id: 'low', label: '낮음', levelValue: 'low'),
            GeminiThinkingOption(
                id: 'medium', label: '중간', levelValue: 'medium'),
            GeminiThinkingOption(id: 'high', label: '높음', levelValue: 'high'),
          ],
          defaultOptionId: 'medium',
        );
      }
      return const GeminiThinkingProfile(
        type: GeminiThinkingParameterType.level,
        options: [
          GeminiThinkingOption(
              id: 'minimal', label: '최소', levelValue: 'minimal'),
          GeminiThinkingOption(id: 'low', label: '낮음', levelValue: 'low'),
          GeminiThinkingOption(
              id: 'medium', label: '중간', levelValue: 'medium'),
          GeminiThinkingOption(id: 'high', label: '높음', levelValue: 'high'),
        ],
        defaultOptionId: 'medium',
      );
    }

    if (apiThinkingSupported == true) {
      return const GeminiThinkingProfile(
        type: GeminiThinkingParameterType.level,
        options: [
          GeminiThinkingOption(id: 'low', label: '낮음', levelValue: 'low'),
          GeminiThinkingOption(
              id: 'medium', label: '중간', levelValue: 'medium'),
          GeminiThinkingOption(id: 'high', label: '높음', levelValue: 'high'),
        ],
        defaultOptionId: 'medium',
      );
    }

    return const GeminiThinkingProfile(
      type: GeminiThinkingParameterType.none,
      options: [],
      defaultOptionId: '',
    );
  }

  Map<String, dynamic>? buildThinkingConfig(String? selectedOptionId) {
    if (type == GeminiThinkingParameterType.none || options.isEmpty) {
      return null;
    }
    final targetId = selectedOptionId ?? defaultOptionId;
    final option = options.firstWhere(
      (o) => o.id == targetId,
      orElse: () => options.first,
    );

    switch (type) {
      case GeminiThinkingParameterType.level:
        if (option.levelValue == null) return null;
        return {'thinkingLevel': option.levelValue};
      case GeminiThinkingParameterType.budget:
        if (option.budgetValue == null) return null;
        return {'thinkingBudget': option.budgetValue};
      case GeminiThinkingParameterType.none:
        return null;
    }
  }
}

/// JSON 설정 파일(`assets/data/gemini_models.json`)에 정의되는 Gemini 모델 스펙
class GeminiModelSpec {
  const GeminiModelSpec({
    required this.id,
    required this.label,
    this.description = '',
    this.supportsWebSearch = true,
    required this.thinkingProfile,
  });

  factory GeminiModelSpec.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString().trim();
    final label = (json['label'] ?? id).toString().trim();
    final description = (json['description'] ?? '').toString().trim();
    final supportsWebSearch = json['supportsWebSearch'] is bool
        ? json['supportsWebSearch'] as bool
        : true;
    return GeminiModelSpec(
      id: id,
      label: label.isEmpty ? id : label,
      description: description,
      supportsWebSearch: supportsWebSearch,
      thinkingProfile: GeminiThinkingProfile.fromJson(json),
    );
  }

  final String id;
  final String label;
  final String description;
  final bool supportsWebSearch;
  final GeminiThinkingProfile thinkingProfile;
}

/// 앱에서 선택 가능한 Gemini 모델 카탈로그 (`assets/data/gemini_models.json`)
class GeminiModelCatalog {
  const GeminiModelCatalog({
    required this.defaultModelId,
    required this.models,
  });

  static const String assetPath = 'assets/data/gemini_models.json';

  final String defaultModelId;
  final List<GeminiModelSpec> models;

  static final GeminiModelCatalog fallback = GeminiModelCatalog(
    defaultModelId: 'gemini-3.1-flash-lite',
    models: [
      GeminiModelSpec(
        id: 'gemini-4-neon',
        label: 'Gemini 4 Neon',
        description: '차세대 플래그십 추론·멀티모달 모델',
        thinkingProfile: GeminiThinkingProfile.forModel('gemini-4-neon'),
      ),
      GeminiModelSpec(
        id: 'gemini-helium',
        label: 'Gemini Helium',
        description: '초고속·경량 차세대 모델',
        thinkingProfile: GeminiThinkingProfile.forModel('gemini-helium'),
      ),
      GeminiModelSpec(
        id: 'gemini-4-hydrogen',
        label: 'Gemini 4 Hydrogen',
        description: '속도와 정확도의 균형을 맞춘 범용 모델',
        thinkingProfile: GeminiThinkingProfile.forModel('gemini-4-hydrogen'),
      ),
      GeminiModelSpec(
        id: 'gemini-3.8-flash',
        label: 'Gemini 3.8 Flash',
        description: '빠른 응답과 안정적인 분석의 Flash 모델',
        thinkingProfile: GeminiThinkingProfile.forModel('gemini-3.8-flash'),
      ),
      GeminiModelSpec(
        id: 'gemini-3.6-flash',
        label: 'Gemini 3.6 Flash',
        description: '일상 식단 분석에 적합한 고속 Flash 모델',
        thinkingProfile: GeminiThinkingProfile.forModel('gemini-3.6-flash'),
      ),
      GeminiModelSpec(
        id: 'gemini-3.5-flash-lite',
        label: 'Gemini 3.5 Flash-Lite',
        description: '가볍고 비용 효율적인 경량 모델',
        thinkingProfile: GeminiThinkingProfile.forModel('gemini-3.5-flash-lite'),
      ),
      GeminiModelSpec(
        id: 'gemini-3.1-flash-lite',
        label: 'Gemini 3.1 Flash-Lite',
        description: '기본 권장 초경량·저비용 모델',
        thinkingProfile: GeminiThinkingProfile.forModel('gemini-3.1-flash-lite'),
      ),
      GeminiModelSpec(
        id: 'gemini-3.1-pro-preview',
        label: 'Gemini 3.1 Pro',
        description: '복합 식단·정밀 추론용 Pro 프리뷰 모델',
        thinkingProfile: GeminiThinkingProfile.forModel('gemini-3.1-pro-preview'),
      ),
      GeminiModelSpec(
        id: 'gemini-3-flash-preview',
        label: 'Gemini 3 Flash',
        description: 'Gemini 3 Flash 프리뷰 모델',
        thinkingProfile: GeminiThinkingProfile.forModel('gemini-3-flash-preview'),
      ),
    ],
  );

  factory GeminiModelCatalog.fromJson(Map<String, dynamic> json) {
    final rawModels = (json['models'] as List?) ?? const [];
    final models = <GeminiModelSpec>[
      for (final item in rawModels)
        if (item is Map)
          GeminiModelSpec.fromJson(Map<String, dynamic>.from(item)),
    ].where((m) => m.id.isNotEmpty).toList(growable: false);

    if (models.isEmpty) {
      return fallback;
    }

    final rawDefault = (json['defaultModelId'] ?? '').toString().trim();
    final hasDefault = models.any((m) => m.id == rawDefault);
    return GeminiModelCatalog(
      defaultModelId: hasDefault ? rawDefault : models.first.id,
      models: List.unmodifiable(models),
    );
  }

  static Future<GeminiModelCatalog> load() async {
    try {
      final raw = await rootBundle.loadString(assetPath);
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return GeminiModelCatalog.fromJson(decoded);
      }
      if (decoded is Map) {
        return GeminiModelCatalog.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // 에셋 미로드 환경(일부 단위 테스트 등)에서는 내장 기본 목록 사용
    }
    return fallback;
  }

  static String normalizeModelId(String modelId) {
    var normalized = modelId.trim().toLowerCase();
    if (normalized.startsWith('models/')) {
      normalized = normalized.substring('models/'.length);
    }
    return normalized;
  }

  GeminiModelSpec? findById(String modelId) {
    final target = normalizeModelId(modelId);
    if (target.isEmpty) return null;
    for (final spec in models) {
      if (normalizeModelId(spec.id) == target) {
        return spec;
      }
    }
    return null;
  }

  String resolveModelId(String? savedId) {
    if (savedId != null) {
      final matched = findById(savedId);
      if (matched != null) return matched.id;
    }
    return defaultModelId;
  }
}

class AiAttachedImage {
  const AiAttachedImage({
    required this.bytes,
    required this.mimeType,
    required this.name,
  });

  final Uint8List bytes;
  final String mimeType;
  final String name;
}

class GeminiUploadedFile {
  const GeminiUploadedFile({
    required this.name,
    required this.uri,
    required this.mimeType,
  });

  final String name;
  final String uri;
  final String mimeType;
}

/// AI가 분석·수정한 개별 음식 초안 (불확실한 영양소는 null 가능)
class AiMealDraft {
  AiMealDraft({
    required this.id,
    required this.name,
    this.calories,
    this.carbs,
    this.sugar,
    this.protein,
    this.fat,
    this.saturatedFat,
    this.transFat,
    this.sodium,
    this.cholesterol,
    this.memo = '',
  });

  final String id;
  String name;
  double? calories;
  double? carbs;
  double? sugar;
  double? protein;
  double? fat;
  double? saturatedFat;
  double? transFat;
  double? sodium;
  double? cholesterol;
  String memo;

  static double? _parseNullableDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  factory AiMealDraft.fromAiJson(Map<String, dynamic> json, String id) {
    return AiMealDraft(
      id: id,
      name: MealNutrition.sanitizeText(
        (json['name'] ?? '').toString(),
        maxLength: MealNutrition.maxNameLength,
      ),
      calories: MealNutrition.sanitizeNullableValue(
        _parseNullableDouble(json['calories']),
        max: MealNutrition.maxCalories,
        decimalPlaces: 0,
      ),
      carbs: MealNutrition.sanitizeNullableValue(
        _parseNullableDouble(json['carbs']),
        max: MealNutrition.maxMacroGrams,
      ),
      sugar: MealNutrition.sanitizeNullableValue(
        _parseNullableDouble(json['sugar']),
        max: MealNutrition.maxMacroGrams,
      ),
      protein: MealNutrition.sanitizeNullableValue(
        _parseNullableDouble(json['protein']),
        max: MealNutrition.maxMacroGrams,
      ),
      fat: MealNutrition.sanitizeNullableValue(
        _parseNullableDouble(json['fat']),
        max: MealNutrition.maxMacroGrams,
      ),
      saturatedFat: MealNutrition.sanitizeNullableValue(
        _parseNullableDouble(json['saturatedFat']),
        max: MealNutrition.maxMacroGrams,
      ),
      transFat: MealNutrition.sanitizeNullableValue(
        _parseNullableDouble(json['transFat']),
        max: MealNutrition.maxMacroGrams,
      ),
      sodium: MealNutrition.sanitizeNullableValue(
        _parseNullableDouble(json['sodium']),
        max: MealNutrition.maxMicroMg,
      ),
      cholesterol: MealNutrition.sanitizeNullableValue(
        _parseNullableDouble(json['cholesterol']),
        max: MealNutrition.maxMicroMg,
      ),
      memo: MealNutrition.sanitizeText(
        (json['memo'] ?? '').toString(),
        maxLength: MealNutrition.maxMemoLength,
      ),
    );
  }

  /// 초안을 정제된 [MealNutrition] 값 객체로 변환
  MealNutrition toNutrition() {
    final c = MealNutrition.sanitizeValue(
      carbs ?? 0,
      max: MealNutrition.maxMacroGrams,
      decimalPlaces: 1,
    );
    final p = MealNutrition.sanitizeValue(
      protein ?? 0,
      max: MealNutrition.maxMacroGrams,
      decimalPlaces: 1,
    );
    final f = MealNutrition.sanitizeValue(
      fat ?? 0,
      max: MealNutrition.maxMacroGrams,
      decimalPlaces: 1,
    );
    final rawCal = MealNutrition.sanitizeNullableValue(
      calories,
      max: MealNutrition.maxCalories,
      decimalPlaces: 0,
    );
    return MealNutrition(
      calories: rawCal ??
          MealNutrition.computeMacroCalories(
            carbs: c,
            protein: p,
            fat: f,
          ),
      carbs: c,
      sugar: sugar ?? 0,
      protein: p,
      fat: f,
      saturatedFat: saturatedFat ?? 0,
      transFat: transFat ?? 0,
      sodium: sodium ?? 0,
      cholesterol: cholesterol ?? 0,
    ).sanitized();
  }

  Map<String, dynamic> toContextJson() {
    return {
      'name': name,
      'calories': calories,
      'carbs': carbs,
      'sugar': sugar,
      'protein': protein,
      'fat': fat,
      'saturatedFat': saturatedFat,
      'transFat': transFat,
      'sodium': sodium,
      'cholesterol': cholesterol,
      'memo': memo,
    };
  }
}

/// 웹 검색을 사용하지 못하고 일반 분석으로 우회된 사유
enum AiWebSearchFallbackReason {
  /// 무료 등급 API 키에서 웹 검색을 사용할 수 없어 일반 분석으로 진행됨
  freeTierBlocked,

  /// 선택한 모델이 google_search 도구를 지원하지 않음(400)
  modelUnsupported,
}

class AiAnalysisResponse {
  const AiAnalysisResponse({
    required this.explanation,
    required this.foods,
    this.webSearchQueries = const [],
    this.webSearchFallbackReason,
  });

  final String explanation;
  final List<AiMealDraft> foods;
  final List<String> webSearchQueries;
  final AiWebSearchFallbackReason? webSearchFallbackReason;

  bool get webSearchUnavailable => webSearchFallbackReason != null;
}

class AiCancelToken {
  bool _isCancelled = false;
  final List<VoidCallback> _listeners = [];

  bool get isCancelled => _isCancelled;

  VoidCallback onCancel(VoidCallback callback) {
    if (_isCancelled) {
      callback();
      return () {};
    }
    _listeners.add(callback);
    return () => _listeners.remove(callback);
  }

  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    for (final cb in List<VoidCallback>.from(_listeners)) {
      cb();
    }
    _listeners.clear();
  }
}
