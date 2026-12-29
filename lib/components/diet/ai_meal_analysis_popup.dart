import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/ai_meal_models.dart';
import '../../models/diet_settings.dart';
import '../../models/meal_nutrition.dart';
import '../../models/nutrient_type.dart';
import '../../services/app_logger.dart';
import '../../services/gemini_service.dart';
import '../../services/image_upload_optimizer.dart';
import '../../state/gemini_settings_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../common/icons/sparkles_icon.dart';
import '../common/plate_tooltip.dart';
import '../common/plate_ui_primitives.dart';
import 'ai_bento_composer.dart';
import 'ai_food_editor_form.dart';
import 'camera_capture_popup.dart';

/// AI 식단 분석 팝업 본문
/// - 텍스트·갤러리 사진·내장 무음 카메라로 음식 입력
/// - 모델별 생각 깊이 조절 + 불확실 영양소 처리 모드(예측값 / 비워두기)
/// - 다중 음식 탭 폼([AiFoodEditorForm]) + 통합 벤토 컴포저([AiBentoComposer]) 조합
class AiMealAnalysisPopup extends StatefulWidget {
  const AiMealAnalysisPopup({
    super.key,
    required this.geminiController,
    required this.dietSettings,
    required this.onSaveMeals,
    required this.onClose,
    this.onPickGalleryImages,
    this.onCaptureCameraImage,
  });

  final GeminiSettingsController geminiController;
  final DietSettings dietSettings;
  final Future<void> Function(List<AiMealDraft> foods) onSaveMeals;
  final VoidCallback onClose;
  final Future<List<AiAttachedImage>> Function()? onPickGalleryImages;
  final Future<AiAttachedImage?> Function()? onCaptureCameraImage;

  @override
  State<AiMealAnalysisPopup> createState() => _AiMealAnalysisPopupState();
}

class _AiConversationTurn {
  const _AiConversationTurn({
    required this.userPrompt,
    required this.aiExplanation,
  });

  final String userPrompt;
  final String aiExplanation;
}

class _AiMealAnalysisPopupState extends State<AiMealAnalysisPopup> {
  static const int maxTurns = 10;
  static const int maxAttachedImages = 10;
  static const String _turnLimitMessage =
      '최대 대화 횟수($maxTurns회)에 도달했습니다. 현재 식단을 저장하거나 팝업을 다시 열어 새로 시작해 주세요';

  final TextEditingController _promptController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _caloriesController = TextEditingController();
  final TextEditingController _memoController = TextEditingController();
  late final Map<NutrientType, TextEditingController> _nutrientControllers;

  final List<AiAttachedImage> _attachedImages = [];
  final List<GeminiUploadedFile> _uploadedFiles = [];
  final List<_AiConversationTurn> _conversationHistory = [];
  final GlobalKey _composerKey = GlobalKey();
  final PlateTooltipController _webSearchTooltipController =
      PlateTooltipController();
  final ValueNotifier<double> _composerHeight = ValueNotifier<double>(200.0);
  bool _composerSyncScheduled = false;
  List<AiMealDraft> _foods = [];
  int _selectedFoodIndex = 0;
  String _explanation = '';
  String _streamingThought = '';
  String? _bannerNotice;
  AiBannerNoticeType _bannerNoticeType = AiBannerNoticeType.info;
  bool _isLoading = false;
  bool _isWebSearching = false;
  List<String> _webSearchQueries = const [];
  bool _isSaving = false;
  AiCancelToken? _cancelToken;

  bool get _isTurnLimitReached => _conversationHistory.length >= maxTurns;

  @override
  void initState() {
    super.initState();
    _nutrientControllers = {
      for (final type in NutrientType.values) type: TextEditingController(),
    };
    _syncComposerHeight();
  }

  void _showBannerNotice(
    String message, {
    AiBannerNoticeType type = AiBannerNoticeType.info,
  }) {
    if (!mounted) return;
    setState(() {
      _bannerNotice = message;
      _bannerNoticeType = type;
    });
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    _composerHeight.dispose();
    _promptController.dispose();
    _nameController.dispose();
    _caloriesController.dispose();
    _memoController.dispose();
    for (final c in _nutrientControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _parseNullable(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return double.tryParse(trimmed);
  }

  void _commitCurrentFormToSelectedDraft({bool notifyUi = false}) {
    if (_foods.isEmpty ||
        _selectedFoodIndex < 0 ||
        _selectedFoodIndex >= _foods.length) {
      return;
    }
    final draft = _foods[_selectedFoodIndex];
    final prevName = draft.name;
    draft
      ..name = _nameController.text.trim()
      ..calories = _parseNullable(_caloriesController.text)
      ..carbs = _parseNullable(_nutrientControllers[NutrientType.carbs]!.text)
      ..sugar = _parseNullable(_nutrientControllers[NutrientType.sugar]!.text)
      ..protein =
          _parseNullable(_nutrientControllers[NutrientType.protein]!.text)
      ..fat = _parseNullable(_nutrientControllers[NutrientType.fat]!.text)
      ..saturatedFat =
          _parseNullable(_nutrientControllers[NutrientType.saturatedFat]!.text)
      ..transFat =
          _parseNullable(_nutrientControllers[NutrientType.transFat]!.text)
      ..sodium = _parseNullable(_nutrientControllers[NutrientType.sodium]!.text)
      ..cholesterol =
          _parseNullable(_nutrientControllers[NutrientType.cholesterol]!.text)
      ..memo = _memoController.text.trim();

    if (notifyUi && prevName != draft.name) {
      setState(() {});
    }
  }

  void _loadDraftIntoForm(int index) {
    if (_foods.isEmpty || index < 0 || index >= _foods.length) {
      _selectedFoodIndex = 0;
      _nameController.clear();
      _caloriesController.clear();
      _memoController.clear();
      for (final c in _nutrientControllers.values) {
        c.clear();
      }
      return;
    }

    _selectedFoodIndex = index;
    final draft = _foods[index];
    _nameController.text = draft.name;
    _caloriesController.text =
        draft.calories != null ? draft.calories!.round().toString() : '';
    _memoController.text = draft.memo;
    _nutrientControllers[NutrientType.carbs]!.text =
        NutrientFormatter.formatNullableNumber(draft.carbs);
    _nutrientControllers[NutrientType.sugar]!.text =
        NutrientFormatter.formatNullableNumber(draft.sugar);
    _nutrientControllers[NutrientType.protein]!.text =
        NutrientFormatter.formatNullableNumber(draft.protein);
    _nutrientControllers[NutrientType.fat]!.text =
        NutrientFormatter.formatNullableNumber(draft.fat);
    _nutrientControllers[NutrientType.saturatedFat]!.text =
        NutrientFormatter.formatNullableNumber(draft.saturatedFat);
    _nutrientControllers[NutrientType.transFat]!.text =
        NutrientFormatter.formatNullableNumber(draft.transFat);
    _nutrientControllers[NutrientType.sodium]!.text =
        NutrientFormatter.formatNullableNumber(draft.sodium);
    _nutrientControllers[NutrientType.cholesterol]!.text =
        NutrientFormatter.formatNullableNumber(draft.cholesterol);
  }

  void _selectFoodTab(int index) {
    if (index == _selectedFoodIndex) return;
    _commitCurrentFormToSelectedDraft();
    setState(() => _loadDraftIntoForm(index));
  }

  void _removeFoodTab(int index) {
    if (index < 0 || index >= _foods.length) return;
    _commitCurrentFormToSelectedDraft();
    setState(() {
      _foods.removeAt(index);
      if (_foods.isEmpty) {
        _selectedFoodIndex = 0;
        _explanation = '';
        _webSearchQueries = const [];
        _bannerNotice = null;
        _conversationHistory.clear();
        _uploadedFiles.clear();
        _loadDraftIntoForm(0);
      } else {
        final int nextIndex;
        if (index < _selectedFoodIndex) {
          nextIndex = _selectedFoodIndex - 1;
        } else if (index == _selectedFoodIndex) {
          nextIndex = index >= _foods.length ? _foods.length - 1 : index;
        } else {
          nextIndex = _selectedFoodIndex;
        }
        _loadDraftIntoForm(nextIndex);
      }
    });
  }

  String _resolveImageMime(String? extension) {
    switch ((extension ?? 'jpg').toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'heic':
      case 'heif':
        return 'image/heic';
      default:
        return 'image/jpeg';
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isLoading || _isTurnLimitReached) return;
    final remaining = maxAttachedImages - _attachedImages.length;
    if (remaining <= 0) {
      _showBannerNotice(
        '사진은 최대 $maxAttachedImages장까지 첨부할 수 있습니다',
        type: AiBannerNoticeType.warning,
      );
      return;
    }

    try {
      if (widget.onPickGalleryImages != null) {
        final picked = await widget.onPickGalleryImages!();
        if (!mounted || picked.isEmpty) return;
        final clipped = picked.take(remaining).toList();
        setState(() => _attachedImages.addAll(clipped));
        if (picked.length > remaining) {
          _showBannerNotice(
            '사진은 최대 $maxAttachedImages장까지 첨부할 수 있습니다',
            type: AiBannerNoticeType.warning,
          );
        }
        return;
      }

      final files = await FilePicker.pickFiles(
        dialogTitle: '음식 사진 선택',
        type: FileType.image,
      );
      if (files.isEmpty) return;

      final added = <AiAttachedImage>[];
      for (final file in files.take(remaining)) {
        final bytes = await file.readAsBytes();
        added.add(
          AiAttachedImage(
            bytes: bytes,
            mimeType: _resolveImageMime(file.extension),
            name: file.name,
          ),
        );
      }
      if (!mounted || added.isEmpty) return;
      setState(() => _attachedImages.addAll(added));
      if (files.length > remaining) {
        _showBannerNotice(
          '사진은 최대 $maxAttachedImages장까지 첨부할 수 있습니다',
          type: AiBannerNoticeType.warning,
        );
      }
    } catch (e) {
      if (!mounted) return;
      AppLogger.error('갤러리 이미지 선택 실패: $e');
      _showBannerNotice('사진을 불러오지 못했습니다', type: AiBannerNoticeType.error);
    }
  }

  Future<void> _captureFromCamera() async {
    if (_isLoading || _isTurnLimitReached) return;
    if (_attachedImages.length >= maxAttachedImages) {
      _showBannerNotice(
        '사진은 최대 $maxAttachedImages장까지 첨부할 수 있습니다',
        type: AiBannerNoticeType.warning,
      );
      return;
    }
    final captured = widget.onCaptureCameraImage != null
        ? await widget.onCaptureCameraImage!()
        : await CameraCapturePopup.show(context);
    if (!mounted || captured == null) return;
    if (_attachedImages.length >= maxAttachedImages) return;
    setState(() => _attachedImages.add(captured));
  }

  void _restorePendingInput(String text, List<AiAttachedImage> images) {
    if (_promptController.text.isEmpty && text.isNotEmpty) {
      _promptController.text = text;
    }
    if (_attachedImages.isEmpty && images.isNotEmpty) {
      _attachedImages.addAll(images);
    }
  }

  Future<void> _sendRequest() async {
    if (_isLoading || _isTurnLimitReached) return;

    final text = _promptController.text.trim();
    if (text.isEmpty && _attachedImages.isEmpty) {
      _showBannerNotice(
        '음식 설명이나 사진을 입력해 주세요',
        type: AiBannerNoticeType.warning,
      );
      return;
    }

    if (widget.geminiController.apiKey.trim().isEmpty) {
      _showBannerNotice(
        '설정 탭에서 Gemini API 키를 먼저 입력해 주세요',
        type: AiBannerNoticeType.warning,
      );
      return;
    }

    _commitCurrentFormToSelectedDraft();

    final pendingImages = List<AiAttachedImage>.from(_attachedImages);
    final token = AiCancelToken();
    _cancelToken = token;

    final webSearchEnabled = widget.geminiController.supportsWebSearch &&
        widget.geminiController.webSearchEnabled;
    setState(() {
      _isLoading = true;
      _isWebSearching = false;
      _webSearchQueries = const [];
      _streamingThought = '';
      _bannerNotice = null;
      _promptController.clear();
      _attachedImages.clear();
    });

    final thinkingConfig = widget.geminiController.thinkingProfile
        .buildThinkingConfig(widget.geminiController.selectedThinkingId);
    final turnNumber = _conversationHistory.length + 1;
    AppLogger.info(
      'AI 식단 분석 요청 시작 (턴 $turnNumber/$maxTurns, 사진 ${pendingImages.length}장, 모드: ${widget.geminiController.estimationMode.name})',
    );

    try {
      final service = widget.geminiController.service;
      final parts = <Map<String, dynamic>>[];

      final optimizedImages = <AiAttachedImage>[];
      for (final img in pendingImages) {
        final optimized = await ImageUploadOptimizer.optimize(img);
        if (token.isCancelled || !mounted) {
          throw const AiCancelledException();
        }
        optimizedImages.add(optimized);
      }

      final newlyUploaded = <GeminiUploadedFile>[];
      if (service.supportsFileUpload) {
        // analyzeMeals가 성공한 뒤에만 세션 캐시(_uploadedFiles)에 반영해 실패/취소 롤백 시 중복 방지
        for (final optimized in optimizedImages) {
          final uploaded = await service.uploadFile(
            apiKey: widget.geminiController.apiKey,
            bytes: optimized.bytes,
            mimeType: optimized.mimeType,
            cancelToken: token,
          );
          newlyUploaded.add(uploaded);
        }

        for (final file in [..._uploadedFiles, ...newlyUploaded]) {
          parts.add({
            'fileData': {
              'mimeType': file.mimeType,
              'fileUri': file.uri,
            },
          });
        }
      } else {
        for (final optimized in optimizedImages) {
          parts.add({
            'inlineData': {
              'mimeType': optimized.mimeType,
              'data': base64Encode(optimized.bytes),
            },
          });
        }
      }

      final effectiveUserPrompt =
          text.isNotEmpty ? text : '첨부한 음식 사진을 분석해 주세요.';
      if (_foods.isNotEmpty || _conversationHistory.isNotEmpty) {
        final currentJson =
            jsonEncode(_foods.map((e) => e.toContextJson()).toList());
        final historyLines = <String>[];
        if (_conversationHistory.isNotEmpty) {
          historyLines.add('이전 대화 기록:');
          for (var i = 0; i < _conversationHistory.length; i++) {
            final turn = _conversationHistory[i];
            historyLines.add('[${i + 1}] 사용자: ${turn.userPrompt}');
            if (turn.aiExplanation.isNotEmpty) {
              historyLines.add('[${i + 1}] AI 설명: ${turn.aiExplanation}');
            }
          }
        }
        parts.add({
          'text': [
            ...historyLines,
            if (_foods.isNotEmpty) '현재 입력된 음식 목록: $currentJson',
            '사용자 수정/추가 요청: $effectiveUserPrompt',
          ].join('\n'),
        });
      } else {
        parts.add({'text': effectiveUserPrompt});
      }

      final result = await service.analyzeMeals(
        apiKey: widget.geminiController.apiKey,
        model: widget.geminiController.model,
        contents: [
          <String, dynamic>{
            'role': 'user',
            'parts': parts,
          },
        ],
        mode: widget.geminiController.estimationMode,
        thinkingConfig: thinkingConfig,
        cancelToken: token,
        enableGoogleSearch: webSearchEnabled,
        onThoughtUpdate: (thought) {
          if (!mounted || token.isCancelled) return;
          final cleaned = thought.replaceAll('**', '').trim();
          if (cleaned != _streamingThought) {
            setState(() => _streamingThought = cleaned);
          }
        },
        onWebSearchStarted: () {
          if (!mounted || token.isCancelled) return;
          setState(() => _isWebSearching = true);
        },
        onWebSearchUpdate: (queries) {
          if (!mounted || token.isCancelled) return;
          setState(() {
            _isWebSearching = true;
            _webSearchQueries = queries;
          });
        },
        onWebSearchFinished: () {
          if (!mounted || token.isCancelled) return;
          setState(() {
            _isWebSearching = false;
            _streamingThought = '';
          });
        },
      );

      if (!mounted) return;
      if (newlyUploaded.isNotEmpty) {
        _uploadedFiles.addAll(newlyUploaded);
      }
      setState(() {
        _conversationHistory.add(
          _AiConversationTurn(
            userPrompt: effectiveUserPrompt,
            aiExplanation: result.explanation,
          ),
        );
        _explanation = result.explanation;
        _isWebSearching = false;
        _webSearchQueries = result.webSearchQueries;
        _streamingThought = '';
        switch (result.webSearchFallbackReason) {
          case AiWebSearchFallbackReason.freeTierBlocked:
            _bannerNotice =
                '무료 등급 API 키에서는 웹 검색을 사용할 수 없어 일반 분석으로 진행했습니다';
            _bannerNoticeType = AiBannerNoticeType.warning;
          case AiWebSearchFallbackReason.modelUnsupported:
            _bannerNotice =
                '선택한 모델이 웹 검색을 지원하지 않아 일반 분석으로 진행했습니다';
            _bannerNoticeType = AiBannerNoticeType.warning;
          case null:
            _bannerNotice = null;
        }
        _foods = result.foods;
        _loadDraftIntoForm(0);
      });
      if (_isTurnLimitReached) {
        FocusScope.of(context).unfocus();
      }
      AppLogger.info('AI 식단 분석 완료 (${result.foods.length}개 항목)');
    } on AiCancelledException {
      AppLogger.info('AI 식단 분석 사용자 취소');
      if (!mounted) return;
      _restorePendingInput(text, pendingImages);
      _showBannerNotice('AI 분석을 정지했습니다');
    } on GeminiApiException catch (e) {
      if (e.detailLog != null) {
        AppLogger.error(e.detailLog!);
      }
      if (e.statusCode == 401 || e.statusCode == 403) {
        widget.geminiController.markValidationError(
          status: GeminiTestStatus.invalidApiKey,
          message: e.message,
        );
      } else if (e.statusCode == 404) {
        widget.geminiController.markValidationError(
          status: GeminiTestStatus.invalidModel,
          message: e.message,
        );
      }
      if (!mounted) return;
      _restorePendingInput(text, pendingImages);
      _showBannerNotice(e.message, type: AiBannerNoticeType.error);
    } catch (e) {
      AppLogger.error('AI 분석 중 예기치 않은 오류: $e');
      if (!mounted) return;
      _restorePendingInput(text, pendingImages);
      _showBannerNotice('AI 분석 중 오류가 발생했습니다', type: AiBannerNoticeType.error);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isWebSearching = false;
          _streamingThought = '';
          if (identical(_cancelToken, token)) {
            _cancelToken = null;
          }
        });
      }
    }
  }

  void _stopRequest() {
    _cancelToken?.cancel();
  }

  Future<void> _handleSaveAll() async {
    if (_isSaving || _isLoading || _foods.isEmpty) return;
    _commitCurrentFormToSelectedDraft();

    for (var i = 0; i < _foods.length; i++) {
      if (_foods[i].name.trim().isEmpty) {
        setState(() {
          _loadDraftIntoForm(i);
          _bannerNotice = '음식 이름을 입력해 주세요';
          _bannerNoticeType = AiBannerNoticeType.warning;
        });
        return;
      }
    }

    setState(() => _isSaving = true);
    try {
      final toSave = List<AiMealDraft>.from(_foods);
      await widget.onSaveMeals(toSave);

      if (!mounted) return;
      widget.onClose();
    } catch (e) {
      if (!mounted) return;
      AppLogger.error('AI 식단 저장 실패: $e');
      _showBannerNotice('식단 저장에 실패했습니다', type: AiBannerNoticeType.error);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildScrollableEmptyState({
    Key? key,
    required String message,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: PlateEmptyState(
              key: key,
              icon: const SparklesIcon(
                size: 36,
                isAnimated: false,
                color: AppColors.borderStrong,
              ),
              message: message,
            ),
          ),
        );
      },
    );
  }

  void _syncComposerHeight() {
    if (_composerSyncScheduled || !mounted) return;
    _composerSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _composerSyncScheduled = false;
      if (!mounted) return;
      final box = _composerKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final next = box.size.height;
      if ((next - _composerHeight.value).abs() > 0.5) {
        _composerHeight.value = next;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final enabledNutrients = widget.dietSettings.enabledNutrientList;

    return ListenableBuilder(
      listenable: widget.geminiController,
      builder: (context, _) {
        final thinkingProfile = widget.geminiController.thinkingProfile;
        final unavailableReason = widget.geminiController.aiUnavailableReason;
        final isDisabled = unavailableReason != null;
        final isWebSearchSupported = widget.geminiController.supportsWebSearch;
        final isWebSearchEnabled =
            isWebSearchSupported && widget.geminiController.webSearchEnabled;

        return Stack(
          fit: StackFit.expand,
          children: [
            // 뒤쪽 전체 영역: 비활성화/안내 상태 또는 인풋 그리드 뒤로 이어지는 식단 편집 폼
            if (isDisabled)
              ValueListenableBuilder<double>(
                valueListenable: _composerHeight,
                builder: (context, composerHeight, child) => Padding(
                  padding: EdgeInsets.only(bottom: composerHeight),
                  child: child,
                ),
                child: _buildScrollableEmptyState(
                  key: const Key('ai_disabled_notice'),
                  message: unavailableReason,
                ),
              )
            else if (_foods.isEmpty)
              ValueListenableBuilder<double>(
                valueListenable: _composerHeight,
                builder: (context, composerHeight, child) => Padding(
                  padding: EdgeInsets.only(bottom: composerHeight),
                  child: child,
                ),
                child: _buildScrollableEmptyState(
                  message: '음식 이름이나 사진을 보내면 영양 성분을 자동으로 채워드립니다',
                ),
              )
            else
              AbsorbPointer(
                absorbing: _isLoading,
                child: AnimatedOpacity(
                  opacity: _isLoading ? 0.55 : 1.0,
                  duration: AppMotion.fast,
                  curve: AppMotion.standardCurve,
                  child: ValueListenableBuilder<double>(
                    valueListenable: _composerHeight,
                    builder: (context, composerHeight, _) => AiFoodEditorForm(
                      foods: _foods,
                      selectedIndex: _selectedFoodIndex,
                      enabledNutrients: enabledNutrients,
                      nameController: _nameController,
                      caloriesController: _caloriesController,
                      memoController: _memoController,
                      nutrientControllers: _nutrientControllers,
                      singleColumn: widget.dietSettings.nutrientDisplayMode ==
                          NutrientDisplayMode.simple,
                      bottomPadding: composerHeight + AppSpacing.md,
                      onSelectTab: _selectFoodTab,
                      onRemoveTab: _removeFoodTab,
                      onFieldChanged: () =>
                          _commitCurrentFormToSelectedDraft(notifyUi: true),
                    ),
                  ),
                ),
              ),

            // 앞쪽 하단: 페이드 마스크 + 통합 상태/설명 배너 + 벤토 입력 그리드
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned.fill(
                    child: PlateEdgeFadeMask(
                      key: const Key('ai_food_editor_bottom_fade'),
                      color: AppColors.surface,
                      colors: [
                        AppColors.surface,
                        AppColors.surface.withValues(alpha: 0.94),
                        AppColors.surface.withValues(alpha: 0.65),
                        AppColors.surface.withValues(alpha: 0.0),
                      ],
                      stops: const [0.0, 0.38, 0.76, 1.0],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: NotificationListener<SizeChangedLayoutNotification>(
                      onNotification: (_) {
                        _syncComposerHeight();
                        return false;
                      },
                      child: SizeChangedLayoutNotifier(
                        child: KeyedSubtree(
                          key: _composerKey,
                          child: AbsorbPointer(
                            absorbing: isDisabled,
                            child: AnimatedOpacity(
                              opacity: isDisabled ? 0.38 : 1.0,
                              duration: AppMotion.fast,
                              curve: AppMotion.standardCurve,
                              child: Builder(
                                builder: (context) {
                                  final bottomInset =
                                      MediaQuery.viewInsetsOf(context).bottom;
                                  return Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      AppSpacing.md,
                                      AppSpacing.sm,
                                      AppSpacing.md,
                                      AppSpacing.md + bottomInset,
                                    ),
                                    child: AiBentoComposer(
                                      promptController: _promptController,
                                      attachedImages: _attachedImages,
                                      isLoading: _isLoading,
                                      isWebSearching: _isWebSearching,
                                      webSearchQueries: _webSearchQueries,
                                      isWebSearchEnabled: isWebSearchEnabled,
                                      isWebSearchSupported:
                                          isWebSearchSupported,
                                      webSearchTooltipController:
                                          _webSearchTooltipController,
                                      onWebSearchToggle: () {
                                        if (!isWebSearchSupported) {
                                          _webSearchTooltipController.toggle();
                                          return;
                                        }
                                        _webSearchTooltipController.hide();
                                        widget.geminiController
                                            .setWebSearchEnabled(
                                          !widget.geminiController
                                              .webSearchEnabled,
                                        );
                                      },
                                      hasFoods: _foods.isNotEmpty,
                                      explanation: _explanation,
                                      streamingThought: _streamingThought,
                                      noticeMessage: _isTurnLimitReached
                                          ? _turnLimitMessage
                                          : _bannerNotice,
                                      noticeType: _isTurnLimitReached
                                          ? AiBannerNoticeType.warning
                                          : _bannerNoticeType,
                                      isInputDisabled: _isTurnLimitReached,
                                      foodCount: _foods.length,
                                      isSaving: _isSaving,
                                      onSaveAll: _handleSaveAll,
                                      mode: widget
                                          .geminiController.estimationMode,
                                      thinkingProfile: thinkingProfile,
                                      selectedThinkingId: widget
                                          .geminiController.selectedThinkingId,
                                      availableModels: widget
                                          .geminiController.availableModels,
                                      selectedModelId:
                                          widget.geminiController.model,
                                      onModelChanged: (id) => widget
                                          .geminiController
                                          .setModel(id),
                                      onRemoveImage: (index) {
                                        if (index < 0 ||
                                            index >= _attachedImages.length) {
                                          return;
                                        }
                                        setState(
                                          () => _attachedImages.removeAt(index),
                                        );
                                      },
                                      onModeChanged: (value) => widget
                                          .geminiController
                                          .setEstimationMode(value),
                                      onThinkingChanged: (value) => widget
                                          .geminiController
                                          .setThinkingId(value),
                                      onCaptureCamera: _captureFromCamera,
                                      onPickGallery: _pickFromGallery,
                                      onSend: _sendRequest,
                                      onStop: _stopRequest,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
