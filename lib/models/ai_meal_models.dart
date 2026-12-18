import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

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

    var normalized = modelName.trim().toLowerCase();
    if (normalized.startsWith('models/')) {
      normalized = normalized.substring('models/'.length);
    }

    if (normalized.contains('gemini-3')) {
      if (normalized.contains('pro')) {
        return const GeminiThinkingProfile(
          type: GeminiThinkingParameterType.level,
          options: [
            GeminiThinkingOption(id: 'low', label: '낮음', levelValue: 'low'),
            GeminiThinkingOption(id: 'high', label: '최대', levelValue: 'high'),
          ],
          defaultOptionId: 'low',
        );
      }
      return const GeminiThinkingProfile(
        type: GeminiThinkingParameterType.level,
        options: [
          GeminiThinkingOption(
              id: 'minimal', label: '낮음', levelValue: 'minimal'),
          GeminiThinkingOption(id: 'low', label: '중간', levelValue: 'low'),
          GeminiThinkingOption(
              id: 'medium', label: '높음', levelValue: 'medium'),
          GeminiThinkingOption(id: 'high', label: '최대', levelValue: 'high'),
        ],
        defaultOptionId: 'minimal',
      );
    }

    if (normalized.contains('gemini-2.5')) {
      if (normalized.contains('pro')) {
        return const GeminiThinkingProfile(
          type: GeminiThinkingParameterType.budget,
          options: [
            GeminiThinkingOption(id: 'low', label: '낮음', budgetValue: 1024),
            GeminiThinkingOption(id: 'medium', label: '중간', budgetValue: 4096),
            GeminiThinkingOption(id: 'high', label: '높음', budgetValue: 12288),
          ],
          defaultOptionId: 'low',
        );
      }
      return const GeminiThinkingProfile(
        type: GeminiThinkingParameterType.budget,
        options: [
          GeminiThinkingOption(id: 'off', label: '낮음', budgetValue: 0),
          GeminiThinkingOption(id: 'low', label: '중간', budgetValue: 1024),
          GeminiThinkingOption(id: 'medium', label: '높음', budgetValue: 4096),
          GeminiThinkingOption(id: 'high', label: '최대', budgetValue: 12288),
        ],
        defaultOptionId: 'off',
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
    final c = carbs ?? 0;
    final p = protein ?? 0;
    final f = fat ?? 0;
    return MealNutrition(
      calories: calories ??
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

class AiAnalysisResponse {
  const AiAnalysisResponse({
    required this.explanation,
    required this.foods,
  });

  final String explanation;
  final List<AiMealDraft> foods;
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
