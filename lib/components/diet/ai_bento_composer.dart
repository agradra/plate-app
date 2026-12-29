import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/ai_meal_models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/icons/camera_icon.dart';
import '../common/icons/forward_icon.dart';
import '../common/icons/gallery_image_icon.dart';
import '../common/icons/globe_icon.dart';
import '../common/plate_tooltip.dart';
import '../common/spring_dropdown.dart';
import 'ai_status_banner.dart';

export 'ai_status_banner.dart' show AiBannerNoticeType;

/// AI 식단 분석 팝업 하단의 통합 상태/설명 배너 + 벤토 입력 그리드 컴포저
class AiBentoComposer extends StatelessWidget {
  const AiBentoComposer({
    super.key,
    required this.promptController,
    required this.attachedImages,
    required this.isLoading,
    this.isWebSearching = false,
    this.webSearchQueries = const [],
    this.isWebSearchEnabled = false,
    this.isWebSearchSupported = true,
    this.webSearchUnsupportedTooltipMessage = '선택한 모델은 웹 검색을 지원하지 않습니다',
    this.webSearchTooltipController,
    this.onWebSearchToggle,
    required this.hasFoods,
    required this.explanation,
    this.streamingThought = '',
    this.noticeMessage,
    this.noticeType = AiBannerNoticeType.info,
    this.isInputDisabled = false,
    this.foodCount = 0,
    this.isSaving = false,
    this.onSaveAll,
    required this.mode,
    required this.thinkingProfile,
    required this.selectedThinkingId,
    this.availableModels = const [],
    this.selectedModelId,
    this.onModelChanged,
    required this.onRemoveImage,
    required this.onModeChanged,
    required this.onThinkingChanged,
    required this.onCaptureCamera,
    required this.onPickGallery,
    required this.onSend,
    required this.onStop,
  });

  final TextEditingController promptController;
  final List<AiAttachedImage> attachedImages;
  final bool isLoading;
  final bool isWebSearching;
  final List<String> webSearchQueries;
  final bool isWebSearchEnabled;
  final bool isWebSearchSupported;
  final String webSearchUnsupportedTooltipMessage;
  final PlateTooltipController? webSearchTooltipController;
  final VoidCallback? onWebSearchToggle;
  final bool hasFoods;
  final String explanation;
  final String streamingThought;
  final String? noticeMessage;
  final AiBannerNoticeType noticeType;
  final bool isInputDisabled;
  final int foodCount;
  final bool isSaving;
  final VoidCallback? onSaveAll;
  final AiEstimationMode mode;
  final GeminiThinkingProfile thinkingProfile;
  final String? selectedThinkingId;
  final List<GeminiModelSpec> availableModels;
  final String? selectedModelId;
  final ValueChanged<String>? onModelChanged;
  final ValueChanged<int> onRemoveImage;
  final ValueChanged<AiEstimationMode> onModeChanged;
  final ValueChanged<String> onThinkingChanged;
  final VoidCallback onCaptureCamera;
  final VoidCallback onPickGallery;
  final VoidCallback onSend;
  final VoidCallback onStop;

  static const Radius _outerR = Radius.circular(AppSpacing.bentoOuterRadius);
  static const Radius _innerR = Radius.circular(AppSpacing.bentoInnerRadius);
  static const double _gap = AppSpacing.bentoGap;
  static const int maxPromptLength = 1000;
  static const Duration _saveRevealDuration = Duration(milliseconds: 420);
  static const Curve _saveRevealCurve = Curves.easeInOutCubic;

  @override
  Widget build(BuildContext context) {
    final hasNotice = noticeMessage != null && noticeMessage!.trim().isNotEmpty;
    final hasTopBanner = isLoading ||
        explanation.isNotEmpty ||
        streamingThought.isNotEmpty ||
        hasNotice;
    final hasSaveButton = foodCount > 0 && onSaveAll != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 상단 통합 상태/설명/생각 스트리밍/오류 배너
        AnimatedSize(
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeInOutCubic,
          alignment: Alignment.bottomCenter,
          child: hasTopBanner
              ? Padding(
                  padding: const EdgeInsets.only(bottom: _gap),
                  child: AiStatusBanner(
                    isLoading: isLoading,
                    isWebSearching: isWebSearching,
                    webSearchQueries: webSearchQueries,
                    hasFoods: hasFoods,
                    explanation: explanation,
                    streamingThought: streamingThought,
                    noticeMessage: noticeMessage,
                    noticeType: noticeType,
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // 1행: 프롬프트 입력 + 카메라/이미지
        _wrapInputDisabled(
          child: _buildPromptRow(hasTopBanner: hasTopBanner),
        ),
        const SizedBox(height: _gap),

        // 2행: 예측값 · 모델 · 생각 수준 · 웹검색
        _wrapInputDisabled(
          child: _buildOptionsRow(),
        ),
        const SizedBox(height: _gap),

        // 3행: (결과 시) 저장하기/모두 저장하기 + 전송/정지
        _buildBottomActionRow(hasSaveButton: hasSaveButton),
      ],
    );
  }

  Widget _wrapInputDisabled({required Widget child}) {
    return AbsorbPointer(
      absorbing: isInputDisabled,
      child: AnimatedOpacity(
        opacity: isInputDisabled ? 0.38 : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.standardCurve,
        child: child,
      ),
    );
  }

  Widget _buildPromptRow({required bool hasTopBanner}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AnimatedContainer(
              duration: AppMotion.normal,
              curve: AppMotion.standardCurve,
              constraints: const BoxConstraints(minHeight: 86),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.only(
                  topLeft: hasTopBanner ? _innerR : _outerR,
                  topRight: _innerR,
                  bottomLeft: _innerR,
                  bottomRight: _innerR,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (attachedImages.isNotEmpty) ...[
                    SizedBox(
                      height: 54,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var index = 0;
                                index < attachedImages.length;
                                index++) ...[
                              if (index > 0)
                                const SizedBox(width: AppSpacing.sm),
                              _AttachedImageThumb(
                                key: ObjectKey(attachedImages[index]),
                                image: attachedImages[index],
                                onRemove: () => onRemoveImage(index),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  TextField(
                    key: const Key('ai_prompt_input'),
                    controller: promptController,
                    enabled: !isInputDisabled,
                    minLines: 1,
                    maxLines: 5,
                    keyboardType: TextInputType.multiline,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(maxPromptLength),
                    ],
                    textAlignVertical: TextAlignVertical.top,
                    style: AppTypography.body,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      hintText: !hasFoods
                          ? '먹은 음식을 입력하거나 사진을 첨부하세요'
                          : '수정하거나 추가할 내용을 입력하세요',
                      hintStyle: AppTypography.bodyMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: _gap),
          SizedBox(
            width: 68,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    label: '카메라 촬영',
                    child: GestureDetector(
                      key: const Key('ai_camera_btn'),
                      onTap: onCaptureCamera,
                      behavior: HitTestBehavior.opaque,
                      child: AnimatedContainer(
                        duration: AppMotion.normal,
                        curve: AppMotion.standardCurve,
                        constraints: const BoxConstraints(minHeight: 40),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.only(
                            topLeft: _innerR,
                            topRight: hasTopBanner ? _innerR : _outerR,
                            bottomLeft: _innerR,
                            bottomRight: _innerR,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: CameraIcon(
                          size: 19,
                          color: AppColors.textPrimary.withValues(alpha: 0.86),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: _gap),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: '사진 첨부',
                    child: GestureDetector(
                      key: const Key('ai_gallery_btn'),
                      onTap: onPickGallery,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 40),
                        decoration: const BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.all(_innerR),
                        ),
                        alignment: Alignment.center,
                        child: GalleryImageIcon(
                          size: 19,
                          color: AppColors.textPrimary.withValues(alpha: 0.86),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionsRow() {
    return SizedBox(
      height: 40,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 2,
            child: _wrapHelpTooltip(
              bubbleKey: const Key('ai_mode_help_tooltip'),
              message:
                  '영양성분 입력 방식이에요.\n불확실한 영양소를 AI가 추정해 채우거나(예측값), 빈칸으로 비워둘 수 있어요.',
              child: SpringDropdown<AiEstimationMode>(
                key: const Key('ai_mode_dropdown'),
                height: 40,
                align: SpringDropdownAlign.left,
                direction: SpringDropdownDirection.up,
                menuWidth: 184,
                backgroundColor: AppColors.surfaceElevated,
                borderRadius: const BorderRadius.all(_innerR),
                triggerPadding: const EdgeInsets.symmetric(horizontal: 8),
                triggerTextStyle: AppTypography.caption.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
                options: [
                  SpringDropdownOption(
                    value: AiEstimationMode.estimate,
                    label: AiEstimationMode.estimate.label,
                    triggerLabel: '예측값',
                    itemKey: const Key('ai_mode_estimate'),
                  ),
                  SpringDropdownOption(
                    value: AiEstimationMode.leaveBlank,
                    label: AiEstimationMode.leaveBlank.label,
                    triggerLabel: '비워두기',
                    itemKey: const Key('ai_mode_blank'),
                  ),
                ],
                value: mode,
                onSelect: onModeChanged,
              ),
            ),
          ),
          if (availableModels.isNotEmpty && onModelChanged != null) ...[
            const SizedBox(width: _gap),
            Expanded(
              flex: 4,
              child: _wrapHelpTooltip(
                bubbleKey: const Key('ai_model_help_tooltip'),
                message: '식단 분석에 사용할 AI 모델이에요.\n상황에 맞게 빠른 모델과 정밀한 모델을 전환할 수 있어요.',
                child: SpringDropdown<String>(
                  key: const Key('gemini_model_dropdown'),
                  height: 40,
                  align: SpringDropdownAlign.stretch,
                  direction: SpringDropdownDirection.up,
                  menuWidth: 210,
                  backgroundColor: AppColors.surfaceElevated,
                  borderRadius: const BorderRadius.all(_innerR),
                  triggerPadding: const EdgeInsets.symmetric(horizontal: 8),
                  triggerTextStyle: AppTypography.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                  options: [
                    for (final spec in availableModels)
                      SpringDropdownOption<String>(
                        value: spec.id,
                        label: spec.label,
                        itemKey: Key('gemini_model_option_${spec.id}'),
                      ),
                  ],
                  value: selectedModelId,
                  onSelect: onModelChanged!,
                ),
              ),
            ),
          ],
          if (thinkingProfile.options.isNotEmpty) ...[
            const SizedBox(width: _gap),
            Expanded(
              flex: 2,
              child: _wrapHelpTooltip(
                bubbleKey: const Key('ai_thinking_help_tooltip'),
                message:
                    'AI 추론 깊이예요.\n높을수록 더 꼼꼼하게 분석하지만, 응답 시간이 조금 더 걸릴 수 있어요.',
                child: SpringDropdown<String>(
                  key: const Key('ai_thinking_dropdown'),
                  height: 40,
                  align: SpringDropdownAlign.right,
                  direction: SpringDropdownDirection.up,
                  menuWidth: 132,
                  backgroundColor: AppColors.surfaceElevated,
                  borderRadius: const BorderRadius.all(_innerR),
                  triggerPadding: const EdgeInsets.symmetric(horizontal: 8),
                  triggerTextStyle: AppTypography.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                  options: [
                    for (final opt in thinkingProfile.options)
                      SpringDropdownOption(
                        value: opt.id,
                        label: opt.label,
                        itemKey: Key('ai_thinking_${opt.id}'),
                      ),
                  ],
                  value: selectedThinkingId,
                  onSelect: onThinkingChanged,
                ),
              ),
            ),
          ],
          const SizedBox(width: _gap),
          _buildWebSearchToggle(),
        ],
      ),
    );
  }

  Widget _buildBottomActionRow({required bool hasSaveButton}) {
    const double compactSendWidth = 68.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        final clampedCompact = compactSendWidth.clamp(0.0, totalWidth);
        final targetGap = totalWidth > clampedCompact ? _gap : 0.0;
        final fullSaveWidth =
            (totalWidth - clampedCompact - targetGap).clamp(0.0, totalWidth);

        return TweenAnimationBuilder<double>(
          tween: Tween<double>(end: hasSaveButton ? 1.0 : 0.0),
          duration: _saveRevealDuration,
          curve: _saveRevealCurve,
          builder: (context, t, _) {
            final currentGap = targetGap * t;
            final sendWidth = totalWidth - (totalWidth - clampedCompact) * t;
            final saveWidth =
                (totalWidth - sendWidth - currentGap).clamp(0.0, totalWidth);
            final showSaveSlot = hasSaveButton || t > 0.001;

            return SizedBox(
              height: 46,
              child: Row(
                children: [
                  if (showSaveSlot)
                    SizedBox(
                      width: saveWidth,
                      height: 46,
                      child: ClipRect(
                        child: Opacity(
                          opacity: t.clamp(0.0, 1.0),
                          child: OverflowBox(
                            minWidth: fullSaveWidth,
                            maxWidth: fullSaveWidth,
                            alignment: Alignment.centerLeft,
                            child: Semantics(
                              button: true,
                              label: foodCount > 1 ? '모두 저장하기' : '저장하기',
                              child: GestureDetector(
                                key: hasSaveButton
                                    ? const Key('ai_save_all_btn')
                                    : null,
                                onTap: (isLoading || isSaving) ? null : onSaveAll,
                                behavior: HitTestBehavior.opaque,
                                child: AnimatedOpacity(
                                  opacity: isLoading ? 0.5 : 1.0,
                                  duration: AppMotion.fast,
                                  curve: AppMotion.standardCurve,
                                  child: Container(
                                    height: 46,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.only(
                                        topLeft: _innerR,
                                        topRight: _innerR,
                                        bottomLeft: _outerR,
                                        bottomRight: _innerR,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: isSaving
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.textOnAccent,
                                            ),
                                          )
                                        : Text(
                                            foodCount > 1 ? '모두 저장하기' : '저장하기',
                                            maxLines: 1,
                                            softWrap: false,
                                            style: AppTypography.label.copyWith(
                                              color: AppColors.textOnAccent,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (currentGap > 0) SizedBox(width: currentGap),
                  SizedBox(
                    width: sendWidth,
                    height: 46,
                    child: _wrapInputDisabled(
                      child: Semantics(
                        button: true,
                        label: isLoading ? '분석 중단' : '분석 요청 보내기',
                        child: GestureDetector(
                          key: isLoading
                              ? const Key('ai_stop_btn')
                              : const Key('ai_send_btn'),
                          onTap: isLoading ? onStop : onSend,
                          behavior: HitTestBehavior.opaque,
                          child: AnimatedContainer(
                            duration: _saveRevealDuration,
                            curve: _saveRevealCurve,
                            height: 46,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.only(
                                topLeft: _innerR,
                                topRight: _innerR,
                                bottomLeft: hasSaveButton ? _innerR : _outerR,
                                bottomRight: _outerR,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: AnimatedSwitcher(
                              duration: AppMotion.fast,
                              switchInCurve: AppMotion.standardCurve,
                              switchOutCurve: AppMotion.standardCurve,
                              transitionBuilder: (child, animation) {
                                final scale =
                                    Tween<double>(begin: 0.65, end: 1.0)
                                        .animate(animation);
                                return FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: scale,
                                    child: child,
                                  ),
                                );
                              },
                              child: isLoading
                                  ? Container(
                                      key: const ValueKey('icon_stop'),
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: AppColors.textOnAccent,
                                        borderRadius:
                                            BorderRadius.circular(3.5),
                                      ),
                                    )
                                  : const ForwardIcon(
                                      key: ValueKey('icon_forward'),
                                      size: 19,
                                      color: AppColors.textOnAccent,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _wrapHelpTooltip({
    required Key bubbleKey,
    required String message,
    required Widget child,
    VoidCallback? onLongPressShow,
  }) {
    return PlateTooltip(
      showOnLongPress: true,
      onLongPressShow: onLongPressShow,
      bubbleKey: bubbleKey,
      message: message,
      side: PlateTooltipSide.top,
      sideOffset: 10,
      maxWidth: 256,
      autoDismissDuration: const Duration(milliseconds: 4200),
      blurSigma: 14.0,
      backgroundColor: AppColors.surface.withValues(alpha: 0.78),
      borderColor: AppColors.primary.withValues(alpha: 0.16),
      textColor: AppColors.textPrimary,
      child: child,
    );
  }

  Widget _buildWebSearchToggle() {
    final webSearchActive = isWebSearchSupported && isWebSearchEnabled;
    final webSearchHelpMessage = isWebSearchSupported
        ? '웹 검색 참고 기능이에요.\n켜면 AI가 제품·음식의 영양정보를 웹에서 찾아 더 정확하게 분석해요.'
        : '웹 검색 참고 기능이에요.\n켜면 AI가 영양정보를 웹에서 찾아 분석하지만, 현재 선택한 모델은 지원하지 않아요.';
    return _wrapHelpTooltip(
      bubbleKey: const Key('ai_web_search_help_tooltip'),
      message: webSearchHelpMessage,
      onLongPressShow: () => webSearchTooltipController?.hide(),
      child: PlateTooltip(
        controller: webSearchTooltipController,
        bubbleKey: const Key('ai_web_search_tooltip'),
        message: webSearchUnsupportedTooltipMessage,
        side: PlateTooltipSide.top,
        sideOffset: 10,
        child: Semantics(
          button: true,
          toggled: webSearchActive,
          label: !isWebSearchSupported
              ? '웹 검색 미지원 모델'
              : (isWebSearchEnabled ? '웹 검색 끄기' : '웹 검색 켜기'),
          child: GestureDetector(
            key: const Key('ai_web_search_toggle'),
            onTap: onWebSearchToggle,
            behavior: HitTestBehavior.opaque,
            child: AnimatedOpacity(
              duration: AppMotion.fast,
              opacity: isWebSearchSupported ? 1.0 : 0.45,
              child: AnimatedContainer(
                duration: AppMotion.normal,
                curve: AppMotion.standardCurve,
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: webSearchActive
                      ? AppColors.primary.withValues(alpha: 0.16)
                      : AppColors.surfaceElevated,
                  borderRadius: const BorderRadius.all(_innerR),
                  border: Border.all(
                    color: webSearchActive
                        ? AppColors.primary.withValues(alpha: 0.45)
                        : Colors.transparent,
                    width: 1,
                  ),
                ),
                alignment: Alignment.center,
                child: GlobeIcon(
                  size: 18,
                  color: webSearchActive
                      ? AppColors.primary
                      : AppColors.textMuted,
                  isOff: !webSearchActive,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

}

class _AttachedImageThumb extends StatelessWidget {
  const _AttachedImageThumb({
    super.key,
    required this.image,
    required this.onRemove,
  });

  final AiAttachedImage image;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final cachePx = (54 * MediaQuery.devicePixelRatioOf(context)).round();
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: Image.memory(
            image.bytes,
            width: 54,
            height: 54,
            cacheWidth: cachePx,
            fit: BoxFit.cover,
          ),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: Semantics(
            button: true,
            label: '첨부 이미지 삭제',
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: AppColors.background.withValues(alpha: 0.72),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 12,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
