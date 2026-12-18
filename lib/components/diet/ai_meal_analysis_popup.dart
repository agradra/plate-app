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
  List<AiMealDraft> _foods = [];
  int _selectedFoodIndex = 0;
  String _explanation = '';
  String _streamingThought = '';
  String? _bannerNotice;
  AiBannerNoticeType _bannerNoticeType = AiBannerNoticeType.info;
  bool _isLoading = false;
  bool _isOverloadedRetrying = false;
  bool _isSaving = false;
  AiCancelToken? _cancelToken;

  bool get _isTurnLimitReached => _conversationHistory.length >= maxTurns;

  @override
  void initState() {
    super.initState();
    _nutrientControllers = {
      for (final type in NutrientType.values) type: TextEditingController(),
    };
    widget.geminiController.addListener(_handleGeminiControllerChanged);
  }

  @override
  void didUpdateWidget(covariant AiMealAnalysisPopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.geminiController != widget.geminiController) {
      oldWidget.geminiController.removeListener(_handleGeminiControllerChanged);
      widget.geminiController.addListener(_handleGeminiControllerChanged);
    }
  }

  void _handleGeminiControllerChanged() {
    if (!mounted) return;
    setState(() {});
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
    widget.geminiController.removeListener(_handleGeminiControllerChanged);
    _cancelToken?.cancel();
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
        NutrientFormatter.formatNullableNumber(draft.calories);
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
    _commitCurrentFormToSelectedDraft();
    setState(() {
      _foods.removeAt(index);
      if (_foods.isEmpty) {
        _selectedFoodIndex = 0;
        _explanation = '';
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
    try {
      if (widget.onPickGalleryImages != null) {
        final picked = await widget.onPickGalleryImages!();
        if (!mounted || picked.isEmpty) return;
        setState(() => _attachedImages.addAll(picked));
        return;
      }

      final files = await FilePicker.pickFiles(
        dialogTitle: '음식 사진 선택',
        type: FileType.image,
      );
      if (files.isEmpty) return;

      final added = <AiAttachedImage>[];
      for (final file in files) {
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
    } catch (e) {
      if (!mounted) return;
      AppLogger.error('갤러리 이미지 선택 실패: $e');
      _showBannerNotice('사진을 불러오지 못했습니다', type: AiBannerNoticeType.error);
    }
  }

  Future<void> _captureFromCamera() async {
    if (_isLoading || _isTurnLimitReached) return;
    final captured = widget.onCaptureCameraImage != null
        ? await widget.onCaptureCameraImage!()
        : await CameraCapturePopup.show(context);
    if (!mounted || captured == null) return;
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

    setState(() {
      _isLoading = true;
      _isOverloadedRetrying = false;
      _streamingThought = '';
      _bannerNotice = null;
      _promptController.clear();
      _attachedImages.clear();
    });

    final thinkingConfig = widget.geminiController.thinkingProfile
        .buildThinkingConfig(widget.geminiController.selectedThinkingId);

    try {
      final service = widget.geminiController.service;
      final parts = <Map<String, dynamic>>[];

      if (service.supportsFileUpload) {
        // 모든 신규 이미지 업로드가 성공한 뒤에만 세션 캐시(_uploadedFiles)에 반영
        final newlyUploaded = <GeminiUploadedFile>[];
        for (final img in pendingImages) {
          final optimized = await ImageUploadOptimizer.optimize(img);
          if (token.isCancelled || !mounted) {
            throw const AiCancelledException();
          }
          final uploaded = await service.uploadFile(
            apiKey: widget.geminiController.apiKey,
            bytes: optimized.bytes,
            mimeType: optimized.mimeType,
            cancelToken: token,
            onOverloadedRetry: () {
              if (!mounted) return;
              setState(() => _isOverloadedRetrying = true);
            },
          );
          newlyUploaded.add(uploaded);
        }
        _uploadedFiles.addAll(newlyUploaded);

        for (final file in _uploadedFiles) {
          parts.add({
            'fileData': {
              'mimeType': file.mimeType,
              'fileUri': file.uri,
            },
          });
        }
      } else {
        for (final img in pendingImages) {
          parts.add({
            'inlineData': {
              'mimeType': img.mimeType,
              'data': base64Encode(img.bytes),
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
        onOverloadedRetry: () {
          if (!mounted) return;
          setState(() => _isOverloadedRetrying = true);
        },
        onThoughtUpdate: (thought) {
          if (!mounted || token.isCancelled) return;
          final cleaned = thought.replaceAll('**', '').trim();
          if (cleaned != _streamingThought) {
            setState(() => _streamingThought = cleaned);
          }
        },
      );

      if (!mounted) return;
      setState(() {
        _conversationHistory.add(
          _AiConversationTurn(
            userPrompt: effectiveUserPrompt,
            aiExplanation: result.explanation,
          ),
        );
        _explanation = result.explanation;
        _streamingThought = '';
        _bannerNotice = null;
        _foods = result.foods;
        _loadDraftIntoForm(0);
      });
      if (_isTurnLimitReached) {
        FocusScope.of(context).unfocus();
      }
      AppLogger.info('AI 식단 분석 완료 (${result.foods.length}개 항목)');
    } on AiCancelledException {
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
          _isOverloadedRetrying = false;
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
    if (_isSaving || _foods.isEmpty) return;
    _commitCurrentFormToSelectedDraft();

    for (var i = 0; i < _foods.length; i++) {
      if (_foods[i].name.trim().isEmpty) {
        setState(() => _loadDraftIntoForm(i));
        _showBannerNotice('음식 이름을 입력해 주세요', type: AiBannerNoticeType.warning);
        return;
      }
    }

    setState(() => _isSaving = true);
    try {
      final toSave = List<AiMealDraft>.from(_foods);
      await widget.onSaveMeals(toSave);

      if (!mounted) return;
      _attachedImages.clear();
      _uploadedFiles.clear();
      _foods = [];
      _explanation = '';
      _bannerNotice = null;
      _conversationHistory.clear();
      _loadDraftIntoForm(0);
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

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final enabledNutrients = widget.dietSettings.enabledNutrientList;

    return ListenableBuilder(
      listenable: widget.geminiController,
      builder: (context, _) {
        final thinkingProfile = widget.geminiController.thinkingProfile;
        final unavailableReason = widget.geminiController.aiUnavailableReason;
        final isDisabled = unavailableReason != null;

        return Column(
          children: [
            // 중단: 비활성화 안내, 결과 폼 또는 초기 안내
            Expanded(
              child: isDisabled
                  ? _buildScrollableEmptyState(
                      key: const Key('ai_disabled_notice'),
                      message: unavailableReason,
                    )
                  : _foods.isEmpty
                      ? _buildScrollableEmptyState(
                          message: '음식 이름이나 사진을 보내면 영양 성분을 자동으로 채워드립니다',
                        )
                      : AbsorbPointer(
                          absorbing: _isLoading,
                          child: AnimatedOpacity(
                            opacity: _isLoading ? 0.55 : 1.0,
                            duration: AppMotion.fast,
                            curve: AppMotion.standardCurve,
                            child: AiFoodEditorForm(
                              foods: _foods,
                              selectedIndex: _selectedFoodIndex,
                              enabledNutrients: enabledNutrients,
                              nameController: _nameController,
                              caloriesController: _caloriesController,
                              memoController: _memoController,
                              nutrientControllers: _nutrientControllers,
                              isSaving: _isSaving,
                              singleColumn:
                                  widget.dietSettings.nutrientDisplayMode ==
                                      NutrientDisplayMode.simple,
                              onSelectTab: _selectFoodTab,
                              onRemoveTab: _removeFoodTab,
                              onFieldChanged: () =>
                                  _commitCurrentFormToSelectedDraft(
                                notifyUi: true,
                              ),
                              onSaveAll: _handleSaveAll,
                            ),
                          ),
                        ),
            ),

            // 하단: 통합 상태/설명 배너 + 벤토 입력 그리드
            AbsorbPointer(
              absorbing: isDisabled,
              child: AnimatedOpacity(
                opacity: isDisabled ? 0.38 : 1.0,
                duration: AppMotion.fast,
                curve: AppMotion.standardCurve,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.md + bottomInset,
                  ),
                  child: AnimatedSize(
                    duration: AppMotion.normal,
                    curve: AppMotion.standardCurve,
                    alignment: Alignment.bottomCenter,
                    child: AiBentoComposer(
                      promptController: _promptController,
                      attachedImages: _attachedImages,
                      isLoading: _isLoading,
                      isOverloadedRetrying: _isOverloadedRetrying,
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
                      mode: widget.geminiController.estimationMode,
                      thinkingProfile: thinkingProfile,
                      selectedThinkingId:
                          widget.geminiController.selectedThinkingId,
                      onRemoveImage: (index) =>
                          setState(() => _attachedImages.removeAt(index)),
                      onModeChanged: (value) =>
                          widget.geminiController.setEstimationMode(value),
                      onThinkingChanged: (value) =>
                          widget.geminiController.setThinkingId(value),
                      onCaptureCamera: _captureFromCamera,
                      onPickGallery: _pickFromGallery,
                      onSend: _sendRequest,
                      onStop: _stopRequest,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
