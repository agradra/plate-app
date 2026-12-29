import 'package:flutter/foundation.dart';
import '../models/ai_meal_models.dart';
import '../services/app_logger.dart';
import '../services/app_services.dart';
import '../services/gemini_service.dart';
import '../services/preferences_service.dart';
import 'safe_change_notifier.dart';

/// Gemini API 키 · 모델명 설정 및 연결 테스트 상태 컨트롤러
class GeminiSettingsController extends ChangeNotifier with SafeChangeNotifier {
  GeminiSettingsController({
    PreferencesService? preferences,
    GeminiService? geminiService,
    GeminiModelCatalog? modelCatalog,
  })  : _preferences = preferences ??
            (AppServices.isInitialized
                ? AppServices.instance.preferences
                : null),
        _geminiService = geminiService ?? const GeminiService(),
        _modelCatalog = modelCatalog ??
            (AppServices.isInitialized
                ? AppServices.instance.geminiModelCatalog
                : GeminiModelCatalog.fallback) {
    _apiKey = _preferences?.getString(PreferenceKeys.geminiApiKey) ?? '';
    final savedModel = _preferences?.getString(PreferenceKeys.geminiModel);
    _model = _modelCatalog.resolveModelId(savedModel);
    final savedMode = _preferences?.getString(PreferenceKeys.aiEstimationMode);
    _estimationMode = AiEstimationMode.values.firstWhere(
      (m) => m.name == savedMode,
      orElse: () => AiEstimationMode.estimate,
    );
    final savedThinking = _preferences?.getString(PreferenceKeys.aiThinkingId);
    _thinkingId = (savedThinking != null && savedThinking.trim().isNotEmpty)
        ? savedThinking.trim()
        : null;
    _webSearchEnabled =
        _preferences?.getBool(PreferenceKeys.aiWebSearchEnabled) ?? false;
  }

  final PreferencesService? _preferences;
  final GeminiService _geminiService;
  final GeminiModelCatalog _modelCatalog;

  late String _apiKey;
  late String _model;
  late AiEstimationMode _estimationMode;
  String? _thinkingId;
  late bool _webSearchEnabled;
  GeminiTestStatus _testStatus = GeminiTestStatus.idle;
  String? _statusMessage;
  bool? _apiThinkingSupported;
  int _testSeq = 0;

  String get apiKey => _apiKey;
  String get model => _model;
  GeminiTestStatus get testStatus => _testStatus;
  String? get statusMessage => _statusMessage;
  bool get isTesting => _testStatus == GeminiTestStatus.testing;
  GeminiService get service => _geminiService;
  List<GeminiModelSpec> get availableModels => _modelCatalog.models;
  GeminiThinkingProfile get thinkingProfile {
    if (_apiThinkingSupported == false) {
      return const GeminiThinkingProfile(
        type: GeminiThinkingParameterType.none,
        options: [],
        defaultOptionId: '',
      );
    }
    final spec = _modelCatalog.findById(_model);
    if (spec != null) {
      return spec.thinkingProfile;
    }
    return GeminiThinkingProfile.forModel(
      _model,
      apiThinkingSupported: _apiThinkingSupported,
    );
  }
  AiEstimationMode get estimationMode => _estimationMode;
  bool get webSearchEnabled => _webSearchEnabled;
  bool get supportsWebSearch =>
      _modelCatalog.findById(_model)?.supportsWebSearch ?? true;

  /// 현재 모델의 생각 깊이 프로필에 맞는 선택 옵션 ID (미저장/미지원 시 모델 기본값)
  String? get selectedThinkingId {
    final profile = thinkingProfile;
    if (profile.options.isEmpty) return null;
    if (_thinkingId != null &&
        profile.options.any((o) => o.id == _thinkingId)) {
      return _thinkingId;
    }
    return profile.defaultOptionId;
  }

  String? get aiUnavailableReason {
    if (_apiKey.trim().isEmpty) {
      return 'Gemini API 키가 입력되지 않았습니다.\n설정 탭에서 API 키를 입력해 주세요.';
    }
    if (_model.trim().isEmpty) {
      return 'Gemini 모델명이 입력되지 않았습니다.\n설정 탭에서 모델명을 입력해 주세요.';
    }
    if (_testStatus == GeminiTestStatus.invalidApiKey) {
      return '유효하지 않은 Gemini API 키입니다.\n설정 탭에서 API 키를 확인해 주세요.';
    }
    if (_testStatus == GeminiTestStatus.invalidModel) {
      return '유효하지 않은 Gemini 모델명입니다.\n설정 탭에서 모델명을 확인해 주세요.';
    }
    return null;
  }

  void markValidationError({
    required GeminiTestStatus status,
    String? message,
  }) {
    if (status != GeminiTestStatus.invalidApiKey &&
        status != GeminiTestStatus.invalidModel) {
      return;
    }
    _testStatus = status;
    if (message != null && message.trim().isNotEmpty) {
      _statusMessage = message.trim();
    }
    safeNotify();
  }

  Future<void> setApiKey(String value) async {
    final next = value.trim();
    if (_apiKey == next) return;
    _testSeq++;
    _apiKey = next;
    _testStatus = GeminiTestStatus.idle;
    _statusMessage = null;
    safeNotify();
    await _preferences?.setString(PreferenceKeys.geminiApiKey, next);
  }

  Future<void> setModel(String value) async {
    final next = value.trim();
    if (_model == next) return;
    _model = next;
    if (_testStatus == GeminiTestStatus.invalidModel) {
      _testStatus = GeminiTestStatus.idle;
      _statusMessage = null;
    }
    _apiThinkingSupported = null;
    safeNotify();
    await _preferences?.setString(PreferenceKeys.geminiModel, next);
  }

  Future<void> setEstimationMode(AiEstimationMode mode) async {
    if (_estimationMode == mode) return;
    _estimationMode = mode;
    safeNotify();
    await _preferences?.setString(PreferenceKeys.aiEstimationMode, mode.name);
  }

  Future<void> setThinkingId(String id) async {
    final next = id.trim();
    if (next.isEmpty || _thinkingId == next) return;
    _thinkingId = next;
    safeNotify();
    await _preferences?.setString(PreferenceKeys.aiThinkingId, next);
  }

  Future<void> setWebSearchEnabled(bool enabled) async {
    if (_webSearchEnabled == enabled) return;
    _webSearchEnabled = enabled;
    safeNotify();
    await _preferences?.setBool(PreferenceKeys.aiWebSearchEnabled, enabled);
  }

  /// 현재 AI 설정이 모두 기본값인지 여부
  bool get isDefault =>
      _apiKey.isEmpty &&
      _model == _modelCatalog.resolveModelId(null) &&
      _estimationMode == AiEstimationMode.estimate &&
      _thinkingId == null &&
      !_webSearchEnabled;

  /// Gemini API 키 · 모델 · 추정 모드 · 생각 깊이 · 웹 검색 설정을 기본값으로 초기화
  Future<void> resetToDefault() async {
    _testSeq++;
    _apiKey = '';
    _model = _modelCatalog.resolveModelId(null);
    _estimationMode = AiEstimationMode.estimate;
    _thinkingId = null;
    _webSearchEnabled = false;
    _testStatus = GeminiTestStatus.idle;
    _statusMessage = null;
    _apiThinkingSupported = null;
    safeNotify();
    await _preferences?.setString(PreferenceKeys.geminiApiKey, '');
    await _preferences?.setString(PreferenceKeys.geminiModel, _model);
    await _preferences?.setString(
      PreferenceKeys.aiEstimationMode,
      _estimationMode.name,
    );
    await _preferences?.setString(PreferenceKeys.aiThinkingId, '');
    await _preferences?.setBool(PreferenceKeys.aiWebSearchEnabled, false);
  }

  Future<GeminiTestResult> testApiKey() async {
    final seq = ++_testSeq;
    _testStatus = GeminiTestStatus.testing;
    _statusMessage = null;
    safeNotify();

    AppLogger.info('Gemini API 키 테스트 시작');

    final result = await _geminiService.testApiKey(apiKey: _apiKey);

    if (isDisposed || seq != _testSeq) {
      return result;
    }

    _testStatus = result.status;
    _statusMessage = result.shortMessage;
    safeNotify();

    switch (result.status) {
      case GeminiTestStatus.valid:
        AppLogger.info(result.detailLog);
      case GeminiTestStatus.invalidModel:
        AppLogger.warning(result.detailLog);
      case GeminiTestStatus.invalidApiKey:
      case GeminiTestStatus.error:
        AppLogger.error(result.detailLog);
      case GeminiTestStatus.idle:
      case GeminiTestStatus.testing:
        break;
    }

    return result;
  }

  Future<GeminiTestResult> testConnection() async {
    final seq = ++_testSeq;
    _testStatus = GeminiTestStatus.testing;
    _statusMessage = null;
    safeNotify();

    final targetModel = _model.trim().isEmpty ? '(없음)' : _model.trim();
    AppLogger.info('Gemini 연결 테스트 시작 (model: $targetModel)');

    final result = await _geminiService.testConnection(
      apiKey: _apiKey,
      model: _model,
    );

    if (isDisposed || seq != _testSeq) {
      return result;
    }

    _testStatus = result.status;
    _statusMessage = result.shortMessage;
    _apiThinkingSupported = result.thinkingSupported;
    safeNotify();

    switch (result.status) {
      case GeminiTestStatus.valid:
        AppLogger.info(result.detailLog);
      case GeminiTestStatus.invalidModel:
        AppLogger.warning(result.detailLog);
      case GeminiTestStatus.invalidApiKey:
      case GeminiTestStatus.error:
        AppLogger.error(result.detailLog);
      case GeminiTestStatus.idle:
      case GeminiTestStatus.testing:
        break;
    }

    return result;
  }
}
