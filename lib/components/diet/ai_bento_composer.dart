import 'package:material_ui/material_ui.dart';

import '../../models/ai_meal_models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/icons/camera_icon.dart';
import '../common/icons/forward_icon.dart';
import '../common/icons/gallery_image_icon.dart';
import '../common/spring_dropdown.dart';

/// AI 식단 분석 팝업 하단의 통합 상태/설명 배너 + 벤토 입력 그리드 컴포저
class AiBentoComposer extends StatelessWidget {
  const AiBentoComposer({
    super.key,
    required this.promptController,
    required this.attachedImages,
    required this.isLoading,
    required this.isOverloadedRetrying,
    required this.hasFoods,
    required this.explanation,
    required this.mode,
    required this.thinkingProfile,
    required this.selectedThinkingId,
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
  final bool isOverloadedRetrying;
  final bool hasFoods;
  final String explanation;
  final AiEstimationMode mode;
  final GeminiThinkingProfile thinkingProfile;
  final String? selectedThinkingId;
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

  @override
  Widget build(BuildContext context) {
    final hasTopBanner = isLoading || explanation.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 상단 통합 상태/설명 배너
        AnimatedSize(
          duration: AppMotion.normal,
          curve: AppMotion.standardCurve,
          alignment: Alignment.bottomCenter,
          child: hasTopBanner
              ? Padding(
                  padding: const EdgeInsets.only(bottom: _gap),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.only(
                        topLeft: _outerR,
                        topRight: _outerR,
                        bottomLeft: _innerR,
                        bottomRight: _innerR,
                      ),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 110),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isLoading)
                              Row(
                                children: [
                                  const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      isOverloadedRetrying
                                          ? '현재 요청이 많아 조금 오래 걸리고 있습니다...'
                                          : (!hasFoods
                                              ? 'AI가 식단을 분석하고 있습니다...'
                                              : '수정 사항을 반영하고 있습니다...'),
                                      key: const Key('ai_loading_status'),
                                      style: AppTypography.caption.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            if (isLoading && explanation.isNotEmpty)
                              const SizedBox(height: AppSpacing.xs2),
                            if (explanation.isNotEmpty)
                              Text(
                                explanation,
                                key: const Key('ai_explanation_box'),
                                style: AppTypography.caption.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // 메인 벤토 입력 그리드
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 좌측 열: 사진+텍스트 입력창 + 드롭다운 2종
              Expanded(
                child: Column(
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
                              minLines: 1,
                              maxLines: 5,
                              keyboardType: TextInputType.multiline,
                              textAlignVertical: TextAlignVertical.top,
                              style: AppTypography.body,
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                                border: InputBorder.none,
                                hintText: !hasFoods
                                    ? '먹은 음식을 입력하거나 사진을 첨부하세요'
                                    : '수정할 내용을 답장으로 입력하세요',
                                hintStyle: AppTypography.bodyMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: _gap),
                    SizedBox(
                      height: 40,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: SpringDropdown<AiEstimationMode>(
                              key: const Key('ai_mode_dropdown'),
                              height: 40,
                              align: SpringDropdownAlign.left,
                              menuWidth: 184,
                              backgroundColor: AppColors.surfaceElevated,
                              borderRadius: const BorderRadius.only(
                                topLeft: _innerR,
                                topRight: _innerR,
                                bottomLeft: _outerR,
                                bottomRight: _innerR,
                              ),
                              triggerPadding:
                                  const EdgeInsets.symmetric(horizontal: 10),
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
                          if (thinkingProfile.options.isNotEmpty) ...[
                            const SizedBox(width: _gap),
                            Expanded(
                              child: SpringDropdown<String>(
                                key: const Key('ai_thinking_dropdown'),
                                height: 40,
                                align: SpringDropdownAlign.stretch,
                                menuWidth: 132,
                                backgroundColor: AppColors.surfaceElevated,
                                borderRadius: const BorderRadius.all(_innerR),
                                triggerPadding:
                                    const EdgeInsets.symmetric(horizontal: 10),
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
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: _gap),

              // 우측 열: 위부터 카메라 · 사진 · 보내기/정지
              SizedBox(
                width: 68,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: GestureDetector(
                        key: const Key('ai_camera_btn'),
                        onTap: onCaptureCamera,
                        behavior: HitTestBehavior.opaque,
                        child: AnimatedContainer(
                          duration: AppMotion.normal,
                          curve: AppMotion.standardCurve,
                          constraints: const BoxConstraints(minHeight: 40),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.only(
                              topLeft: _innerR,
                              topRight: hasTopBanner ? _innerR : _outerR,
                              bottomLeft: _innerR,
                              bottomRight: _innerR,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const CameraIcon(
                            size: 19,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: _gap),
                    Expanded(
                      child: GestureDetector(
                        key: const Key('ai_gallery_btn'),
                        onTap: onPickGallery,
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 40),
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.all(_innerR),
                          ),
                          alignment: Alignment.center,
                          child: const GalleryImageIcon(
                            size: 19,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: _gap),
                    GestureDetector(
                      key: isLoading
                          ? const Key('ai_stop_btn')
                          : const Key('ai_send_btn'),
                      onTap: isLoading ? onStop : onSend,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 40,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.only(
                            topLeft: _innerR,
                            topRight: _innerR,
                            bottomLeft: _innerR,
                            bottomRight: _outerR,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: AnimatedSwitcher(
                          duration: AppMotion.fast,
                          switchInCurve: AppMotion.standardCurve,
                          switchOutCurve: AppMotion.standardCurve,
                          transitionBuilder: (child, animation) {
                            final scale = Tween<double>(begin: 0.65, end: 1.0)
                                .animate(animation);
                            return FadeTransition(
                              opacity: animation,
                              child:
                                  ScaleTransition(scale: scale, child: child),
                            );
                          },
                          child: isLoading
                              ? Container(
                                  key: const ValueKey('icon_stop'),
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: AppColors.textOnAccent,
                                    borderRadius: BorderRadius.circular(3.5),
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AttachedImageThumb extends StatelessWidget {
  const _AttachedImageThumb({
    required this.image,
    required this.onRemove,
  });

  final AiAttachedImage image;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: Image.memory(
            image.bytes,
            width: 54,
            height: 54,
            fit: BoxFit.cover,
          ),
        ),
        Positioned(
          top: 2,
          right: 2,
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
      ],
    );
  }
}
