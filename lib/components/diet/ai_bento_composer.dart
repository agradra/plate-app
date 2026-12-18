import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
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

/// AI 상단 설명 배너에 표시되는 알림/오류 유형
enum AiBannerNoticeType {
  info,
  warning,
  error,
}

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
    this.streamingThought = '',
    this.noticeMessage,
    this.noticeType = AiBannerNoticeType.info,
    this.isInputDisabled = false,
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
  final String streamingThought;
  final String? noticeMessage;
  final AiBannerNoticeType noticeType;
  final bool isInputDisabled;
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
    final hasNotice = noticeMessage != null && noticeMessage!.trim().isNotEmpty;
    final hasTopBanner = isLoading ||
        explanation.isNotEmpty ||
        streamingThought.isNotEmpty ||
        hasNotice;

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
                  child: _AiStatusBanner(
                    isLoading: isLoading,
                    isOverloadedRetrying: isOverloadedRetrying,
                    hasFoods: hasFoods,
                    explanation: explanation,
                    streamingThought: streamingThought,
                    noticeMessage: noticeMessage,
                    noticeType: noticeType,
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // 메인 벤토 입력 그리드
        AbsorbPointer(
          absorbing: isInputDisabled,
          child: AnimatedOpacity(
            opacity: isInputDisabled ? 0.38 : 1.0,
            duration: AppMotion.fast,
            curve: AppMotion.standardCurve,
            child: IntrinsicHeight(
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
                              enabled: !isInputDisabled,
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
                              direction: SpringDropdownDirection.up,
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
                                direction: SpringDropdownDirection.up,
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

/// AI 분석 상태·실시간 생각 스트리밍·오류/안내·최종 설명을 표시하는 상단 배너
class _AiStatusBanner extends StatefulWidget {
  const _AiStatusBanner({
    required this.isLoading,
    required this.isOverloadedRetrying,
    required this.hasFoods,
    required this.explanation,
    required this.streamingThought,
    this.noticeMessage,
    this.noticeType = AiBannerNoticeType.info,
  });

  final bool isLoading;
  final bool isOverloadedRetrying;
  final bool hasFoods;
  final String explanation;
  final String streamingThought;
  final String? noticeMessage;
  final AiBannerNoticeType noticeType;

  @override
  State<_AiStatusBanner> createState() => _AiStatusBannerState();
}

class _AiStatusBannerState extends State<_AiStatusBanner>
    with TickerProviderStateMixin {
  /// 최대 타이핑 출력 속도 (초당 글자 수) — 빠른 모델에서도 부드러운 SSE 느낌 유지
  static const double _thoughtCharsPerSec = 85.0;
  static const double _explanationCharsPerSec = 115.0;

  final ScrollController _scrollController = ScrollController();
  late final AnimationController _glowController;
  late final AnimationController _stateController;
  late final CurvedAnimation _stateCurve;
  late final Ticker _typeTicker;

  bool _reduceMotion = false;

  // 보더·글로우 상태 보간 트윈
  late ColorTween _borderColorTween;
  late ColorTween _glowColorTween;
  late Tween<double> _thinkingOpacityTween;
  late Tween<double> _problemGlowTween;

  // 타이핑 스트리밍 표시 상태
  String _thoughtSource = '';
  double _visibleThoughtChars = 0.0;
  String _explanationSource = '';
  double _visibleExplanationChars = 0.0;
  Duration? _lastTypeElapsed;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _stateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      value: 1.0,
    );
    _stateCurve = CurvedAnimation(
      parent: _stateController,
      curve: Curves.easeInOutCubic,
    );
    _stateController.addStatusListener(_handleStateAnimationStatus);
    _typeTicker = createTicker(_onTypeTick);

    final initial = _computeVisualTargets();
    _borderColorTween = ColorTween(begin: initial.border, end: initial.border);
    _glowColorTween = ColorTween(begin: initial.glow, end: initial.glow);
    _thinkingOpacityTween =
        Tween<double>(begin: initial.thinkingOpacity, end: initial.thinkingOpacity);
    _problemGlowTween =
        Tween<double>(begin: initial.problemGlow, end: initial.problemGlow);

    _thoughtSource = widget.streamingThought;
    _visibleThoughtChars = _thoughtSource.characters.length.toDouble();
    _explanationSource = widget.explanation;
    _visibleExplanationChars = _explanationSource.characters.length.toDouble();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _visibleThoughtChars = _thoughtSource.characters.length.toDouble();
      _visibleExplanationChars = _explanationSource.characters.length.toDouble();
      if (_typeTicker.isActive) _typeTicker.stop();
    }
    _syncGlowAnimation();
  }

  void _handleStateAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !widget.isLoading) {
      if (_glowController.isAnimating) {
        _glowController.stop();
      }
    }
  }

  ({
    Color border,
    Color glow,
    double thinkingOpacity,
    double problemGlow,
  }) _computeVisualTargets() {
    final trimmedNotice = widget.noticeMessage?.trim() ?? '';
    final showNotice = !widget.isLoading && trimmedNotice.isNotEmpty;
    final isError =
        showNotice && widget.noticeType == AiBannerNoticeType.error;
    final isProblem = showNotice &&
        (widget.noticeType == AiBannerNoticeType.error ||
            widget.noticeType == AiBannerNoticeType.warning);

    final Color border;
    if (isError) {
      border = AppColors.danger.withValues(alpha: 0.48);
    } else if (isProblem) {
      border = AppColors.danger.withValues(alpha: 0.34);
    } else if (widget.isLoading && widget.isOverloadedRetrying) {
      border = AppColors.danger.withValues(alpha: 0.28);
    } else {
      border = AppColors.borderStrong.withValues(alpha: 0.65);
    }

    final glow = widget.isOverloadedRetrying
        ? AppColors.danger
        : AppColors.primary;
    final thinkingOpacity = widget.isLoading ? 1.0 : 0.0;
    final problemGlow = !widget.isLoading && isProblem
        ? (isError ? 0.18 : 0.11)
        : 0.0;

    return (
      border: border,
      glow: glow,
      thinkingOpacity: thinkingOpacity,
      problemGlow: problemGlow,
    );
  }

  void _animateVisualTargets() {
    final t = _stateCurve.value;
    final currentBorder =
        _borderColorTween.transform(t) ?? AppColors.borderStrong;
    final currentGlow = _glowColorTween.transform(t) ?? AppColors.primary;
    final currentThinking = _thinkingOpacityTween.transform(t);
    final currentProblem = _problemGlowTween.transform(t);

    final next = _computeVisualTargets();
    if (currentBorder == next.border &&
        currentGlow == next.glow &&
        (currentThinking - next.thinkingOpacity).abs() < 0.001 &&
        (currentProblem - next.problemGlow).abs() < 0.001) {
      return;
    }

    _borderColorTween = ColorTween(begin: currentBorder, end: next.border);
    _glowColorTween = ColorTween(begin: currentGlow, end: next.glow);
    _thinkingOpacityTween =
        Tween<double>(begin: currentThinking, end: next.thinkingOpacity);
    _problemGlowTween =
        Tween<double>(begin: currentProblem, end: next.problemGlow);

    if (_reduceMotion) {
      _stateController.value = 1.0;
    } else {
      _stateController.forward(from: 0.0);
    }
  }

  void _syncGlowAnimation() {
    if (_reduceMotion) {
      if (_glowController.isAnimating) _glowController.stop();
      return;
    }
    if (widget.isLoading) {
      if (!_glowController.isAnimating) {
        _glowController.repeat();
      }
    } else if (!_stateController.isAnimating) {
      if (_glowController.isAnimating) {
        _glowController.stop();
      }
    }
  }

  void _syncTypedText({
    required String nextThought,
    required String nextExplanation,
  }) {
    var needsTicker = false;

    if (nextThought != _thoughtSource) {
      final isPrefixExtension =
          _thoughtSource.isNotEmpty && nextThought.startsWith(_thoughtSource);
      _thoughtSource = nextThought;
      if (_reduceMotion || nextThought.isEmpty) {
        _visibleThoughtChars = nextThought.characters.length.toDouble();
      } else if (!isPrefixExtension) {
        _visibleThoughtChars = 0.0;
      }
      if (_visibleThoughtChars < _thoughtSource.characters.length) {
        needsTicker = true;
      }
    }

    if (nextExplanation != _explanationSource) {
      _explanationSource = nextExplanation;
      if (_reduceMotion || nextExplanation.isEmpty || widget.isLoading) {
        _visibleExplanationChars = nextExplanation.characters.length.toDouble();
      } else {
        _visibleExplanationChars = 0.0;
      }
      if (_visibleExplanationChars < _explanationSource.characters.length) {
        needsTicker = true;
      }
    }

    if (needsTicker && !_reduceMotion) {
      if (!_typeTicker.isActive) {
        _lastTypeElapsed = null;
        _typeTicker.start();
      }
    }
  }

  void _onTypeTick(Duration elapsed) {
    final prev = _lastTypeElapsed;
    _lastTypeElapsed = elapsed;
    final rawDt = prev == null
        ? 1 / 60
        : (elapsed - prev).inMicroseconds / 1000000.0;
    final dt = rawDt.clamp(1 / 240, 1 / 20);

    var changed = false;
    var stillTyping = false;

    final thoughtTotal = _thoughtSource.characters.length;
    if (widget.isLoading && _visibleThoughtChars < thoughtTotal) {
      _visibleThoughtChars = math.min(
        thoughtTotal.toDouble(),
        _visibleThoughtChars + _thoughtCharsPerSec * dt,
      );
      changed = true;
      if (_visibleThoughtChars < thoughtTotal) {
        stillTyping = true;
      }
    }

    final explanationTotal = _explanationSource.characters.length;
    if (!widget.isLoading && _visibleExplanationChars < explanationTotal) {
      _visibleExplanationChars = math.min(
        explanationTotal.toDouble(),
        _visibleExplanationChars + _explanationCharsPerSec * dt,
      );
      changed = true;
      if (_visibleExplanationChars < explanationTotal) {
        stillTyping = true;
      }
    }

    if (!stillTyping && _typeTicker.isActive) {
      _typeTicker.stop();
      _lastTypeElapsed = null;
    }

    if (changed && mounted) {
      setState(() {});
      if (widget.isLoading && _thoughtSource.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scrollController.hasClients) return;
          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant _AiStatusBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLoading != oldWidget.isLoading ||
        widget.isOverloadedRetrying != oldWidget.isOverloadedRetrying ||
        widget.noticeMessage != oldWidget.noticeMessage ||
        widget.noticeType != oldWidget.noticeType) {
      _animateVisualTargets();
      _syncGlowAnimation();
    }
    if (widget.streamingThought != oldWidget.streamingThought ||
        widget.explanation != oldWidget.explanation ||
        widget.isLoading != oldWidget.isLoading) {
      _syncTypedText(
        nextThought: widget.streamingThought,
        nextExplanation: widget.explanation,
      );
      // 생각 스트리밍 종료 -> 최종 설명 전환 시 스크롤 위치를 맨 위로 복원
      if (oldWidget.isLoading && !widget.isLoading) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scrollController.hasClients) return;
          if (_scrollController.offset > 0) {
            _scrollController.jumpTo(0);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _typeTicker.dispose();
    _stateController.removeStatusListener(_handleStateAnimationStatus);
    _stateCurve.dispose();
    _stateController.dispose();
    _glowController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Color _noticeColor(AiBannerNoticeType type) {
    switch (type) {
      case AiBannerNoticeType.error:
        return AppColors.danger;
      case AiBannerNoticeType.warning:
        return AppColors.warning;
      case AiBannerNoticeType.info:
        return AppColors.textSecondary;
    }
  }

  IconData _noticeIcon(AiBannerNoticeType type) {
    switch (type) {
      case AiBannerNoticeType.error:
        return Icons.error_outline_rounded;
      case AiBannerNoticeType.warning:
        return Icons.warning_amber_rounded;
      case AiBannerNoticeType.info:
        return Icons.info_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final showThought =
        widget.isLoading && widget.streamingThought.isNotEmpty;
    final trimmedNotice = widget.noticeMessage?.trim() ?? '';
    final showNotice = !widget.isLoading && trimmedNotice.isNotEmpty;
    final showExplanation = !showThought && widget.explanation.isNotEmpty;
    final isErrorNotice =
        showNotice && widget.noticeType == AiBannerNoticeType.error;
    final statusColor = widget.isOverloadedRetrying
        ? AppColors.warning
        : AppColors.textSecondary;
    final statusLabel = widget.isOverloadedRetrying
        ? '현재 요청이 많아 조금 오래 걸리고 있습니다...'
        : (showThought
            ? 'AI가 생각하고 있습니다...'
            : (!widget.hasFoods
                ? 'AI가 식단을 분석하고 있습니다...'
                : '수정 사항을 반영하고 있습니다...'));

    final displayedThought = showThought
        ? _thoughtSource.characters
            .take(_visibleThoughtChars.ceil())
            .toString()
        : '';
    final displayedExplanation = showExplanation
        ? _explanationSource.characters
            .take(_visibleExplanationChars.ceil())
            .toString()
        : '';

    final explanationStyle = AppTypography.caption.copyWith(
      color: isErrorNotice
          ? AppColors.danger.withValues(alpha: 0.85)
          : AppColors.textSecondary,
    );

    final Widget bodyContent;
    if (showThought) {
      bodyContent = Text(
        displayedThought,
        key: const Key('ai_thought_stream_box'),
        style: AppTypography.caption.copyWith(
          color: AppColors.textMuted,
          height: 1.45,
        ),
      );
    } else if (showExplanation) {
      final totalChars = _explanationSource.characters;
      final visibleCount = _visibleExplanationChars.ceil().clamp(0, totalChars.length);
      final remainingText = totalChars.skip(visibleCount).toString();
      // 미출력 뒷부분을 투명 텍스트로 유지해 타이핑 중 줄바꿈 높이 점프 없이 부드럽게 출력
      bodyContent = remainingText.isEmpty
          ? Text(
              displayedExplanation,
              key: const Key('ai_explanation_box'),
              style: explanationStyle,
            )
          : Text.rich(
              TextSpan(
                style: explanationStyle,
                children: [
                  TextSpan(text: displayedExplanation),
                  TextSpan(
                    text: remainingText,
                    style: explanationStyle.copyWith(color: Colors.transparent),
                  ),
                ],
              ),
              key: const Key('ai_explanation_box'),
            );
    } else {
      bodyContent = const SizedBox.shrink(key: ValueKey('ai_empty_body'));
    }

    const bannerRadius = BorderRadius.only(
      topLeft: Radius.circular(AppSpacing.bentoOuterRadius),
      topRight: Radius.circular(AppSpacing.bentoOuterRadius),
      bottomLeft: Radius.circular(AppSpacing.bentoInnerRadius),
      bottomRight: Radius.circular(AppSpacing.bentoInnerRadius),
    );

    return ClipRRect(
      borderRadius: bannerRadius,
      child: AnimatedBuilder(
        animation: Listenable.merge([_glowController, _stateController]),
        builder: (context, child) {
          final t = _stateCurve.value;
          return CustomPaint(
            foregroundPainter: _BannerBorderPainter(
              borderRadius: bannerRadius,
              phase: _glowController.value,
              borderColor:
                  _borderColorTween.transform(t) ?? AppColors.borderStrong,
              glowColor: _glowColorTween.transform(t) ?? AppColors.primary,
              thinkingOpacity:
                  _thinkingOpacityTween.transform(t).clamp(0.0, 1.0),
              problemGlowAlpha:
                  _problemGlowTween.transform(t).clamp(0.0, 1.0),
            ),
            child: child,
          );
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
          decoration: const BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: bannerRadius,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 110),
            child: SingleChildScrollView(
              controller: _scrollController,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 로딩 상태 행: 부드러운 세로 접힘 + 페이드
                  AnimatedSize(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOutCubic,
                    alignment: Alignment.topLeft,
                    child: widget.isLoading
                        ? Padding(
                            padding: EdgeInsets.only(
                              bottom: (showThought || showExplanation)
                                  ? AppSpacing.xs2
                                  : 0,
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: widget.isOverloadedRetrying
                                        ? AppColors.warning
                                        : AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: AnimatedSwitcher(
                                    key: const Key('ai_loading_status'),
                                    duration: AppMotion.fast,
                                    switchInCurve: AppMotion.standardCurve,
                                    switchOutCurve: AppMotion.standardCurve,
                                    layoutBuilder:
                                        (currentChild, previousChildren) =>
                                            Stack(
                                      alignment: Alignment.centerLeft,
                                      children: [
                                        ...previousChildren,
                                        ?currentChild,
                                      ],
                                    ),
                                    child: Text(
                                      statusLabel,
                                      key: ValueKey('ai_loading_$statusLabel'),
                                      style: AppTypography.caption.copyWith(
                                        color: statusColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),

                  // 오류/안내 행: 부드러운 세로 펼침/접힘
                  AnimatedSize(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOutCubic,
                    alignment: Alignment.topLeft,
                    child: showNotice
                        ? Padding(
                            padding: EdgeInsets.only(
                              bottom: showExplanation ? AppSpacing.xs2 : 0,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: Icon(
                                    _noticeIcon(widget.noticeType),
                                    size: 14,
                                    color: _noticeColor(widget.noticeType),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs2),
                                Expanded(
                                  child: Text(
                                    trimmedNotice,
                                    key: const Key('ai_banner_notice'),
                                    style: AppTypography.caption.copyWith(
                                      color: _noticeColor(widget.noticeType),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),

                  // 생각 스트리밍 <-> 최종 설명 크로스페이드 전환
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    layoutBuilder: (currentChild, previousChildren) => Stack(
                      alignment: Alignment.topLeft,
                      children: [
                        ...previousChildren,
                        ?currentChild,
                      ],
                    ),
                    child: bodyContent,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 배너 외곽의 미세한 보더와 생각 중 흐르는 이너 쉐도우/글로우, 오류 시 붉은 보더를 부드럽게 보간해 그리는 페인터
class _BannerBorderPainter extends CustomPainter {
  const _BannerBorderPainter({
    required this.borderRadius,
    required this.phase,
    required this.borderColor,
    required this.glowColor,
    required this.thinkingOpacity,
    required this.problemGlowAlpha,
  });

  final BorderRadius borderRadius;
  final double phase;
  final Color borderColor;
  final Color glowColor;
  final double thinkingOpacity;
  final double problemGlowAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final outerRRect = borderRadius.toRRect(rect);
    final strokeRRect = borderRadius.toRRect(rect.deflate(0.5));

    // 1. 기본/상태 보간 보더
    canvas.drawRRect(
      strokeRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = borderColor,
    );

    // 2. 오류/문제 시 미세한 붉은 이너 글로우 (부드러운 페이드 인/아웃)
    if (problemGlowAlpha > 0.001) {
      canvas.save();
      canvas.clipRRect(outerRRect);
      canvas.drawRRect(
        outerRRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..color = AppColors.danger.withValues(alpha: problemGlowAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
      );
      canvas.restore();
    }

    // 3. 생각/분석 중일 때 테두리 안쪽을 따라 흐르는 이너 그림자/글로우
    if (thinkingOpacity > 0.001) {
      final angle = phase * math.pi * 2.0;
      final innerSweep = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2.0,
        transform: GradientRotation(angle),
        colors: [
          glowColor.withValues(alpha: 0.0),
          glowColor.withValues(alpha: 0.20 * thinkingOpacity),
          glowColor.withValues(alpha: 0.34 * thinkingOpacity),
          glowColor.withValues(alpha: 0.14 * thinkingOpacity),
          glowColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.22, 0.36, 0.52, 0.72],
      );

      final edgeSweep = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2.0,
        transform: GradientRotation(angle),
        colors: [
          glowColor.withValues(alpha: 0.0),
          glowColor.withValues(alpha: 0.46 * thinkingOpacity),
          glowColor.withValues(alpha: 0.0),
        ],
        stops: const [0.16, 0.36, 0.58],
      );

      canvas.save();
      canvas.clipRRect(outerRRect);
      canvas.drawRRect(
        outerRRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.0
          ..shader = innerSweep.createShader(rect)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0),
      );
      canvas.drawRRect(
        strokeRRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..shader = edgeSweep.createShader(rect),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BannerBorderPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.glowColor != glowColor ||
        oldDelegate.thinkingOpacity != thinkingOpacity ||
        oldDelegate.problemGlowAlpha != problemGlowAlpha ||
        oldDelegate.borderRadius != borderRadius;
  }
}
