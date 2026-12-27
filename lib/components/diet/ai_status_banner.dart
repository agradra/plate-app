import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/icons/dots_scale_rotate_icon.dart';
import '../common/icons/spinning_globe_icon.dart';
import 'ai_banner_border_painter.dart';

/// AI 상단 설명 배너에 표시되는 알림/오류 유형
enum AiBannerNoticeType {
  info,
  warning,
  error,
}

/// AI 분석 상태·실시간 생각 스트리밍·오류/안내·최종 설명을 표시하는 상단 배너
class AiStatusBanner extends StatefulWidget {
  const AiStatusBanner({
    super.key,
    required this.isLoading,
    this.isWebSearching = false,
    this.webSearchQueries = const [],
    required this.hasFoods,
    required this.explanation,
    required this.streamingThought,
    this.noticeMessage,
    this.noticeType = AiBannerNoticeType.info,
  });

  final bool isLoading;
  final bool isWebSearching;
  final List<String> webSearchQueries;
  final bool hasFoods;
  final String explanation;
  final String streamingThought;
  final String? noticeMessage;
  final AiBannerNoticeType noticeType;

  @override
  State<AiStatusBanner> createState() => _AiStatusBannerState();
}

class _AiStatusBannerState extends State<AiStatusBanner>
    with TickerProviderStateMixin {
  /// 최대 타이핑 출력 속도 (초당 글자 수)
  static const double _thoughtCharsPerSec = 85.0;
  static const double _explanationCharsPerSec = 115.0;

  final ScrollController _scrollController = ScrollController();
  late final AnimationController _glowController;
  late final AnimationController _stateController;
  late final CurvedAnimation _stateCurve;
  late final Listenable _borderAnimation;
  late final Ticker _typeTicker;

  bool _reduceMotion = false;
  bool _scrollSyncScheduled = false;

  // 보더·글로우 상태 보간 트윈
  late ColorTween _borderColorTween;
  late ColorTween _problemGlowColorTween;
  late Tween<double> _thinkingOpacityTween;
  late Tween<double> _problemGlowTween;

  // 타이핑 스트리밍 상태 (사전 계산된 UTF-16 그래핌 경계 오프셋 + 정수 변경 시에만 ValueNotifier 갱신)
  String _thoughtSource = '';
  List<int> _thoughtEndOffsets = const [];
  double _visibleThoughtChars = 0.0;
  final ValueNotifier<int> _visibleThoughtCount = ValueNotifier<int>(0);

  String _explanationSource = '';
  List<int> _explanationEndOffsets = const [];
  double _visibleExplanationChars = 0.0;
  final ValueNotifier<int> _visibleExplanationCount = ValueNotifier<int>(0);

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
    _borderAnimation = Listenable.merge([_glowController, _stateController]);
    _stateController.addStatusListener(_handleStateAnimationStatus);
    _typeTicker = createTicker(_onTypeTick);

    final initial = _computeVisualTargets();
    _borderColorTween = ColorTween(begin: initial.border, end: initial.border);
    _problemGlowColorTween =
        ColorTween(begin: initial.problemColor, end: initial.problemColor);
    _thinkingOpacityTween = Tween<double>(
      begin: initial.thinkingOpacity,
      end: initial.thinkingOpacity,
    );
    _problemGlowTween =
        Tween<double>(begin: initial.problemGlow, end: initial.problemGlow);

    _setThoughtSource(widget.streamingThought, revealImmediately: true);
    _setExplanationSource(widget.explanation, revealImmediately: true);
  }

  List<int> _buildGraphemeEndOffsets(
    String text, {
    List<int>? priorOffsets,
  }) {
    if (text.isEmpty) return const [];
    final offsets =
        priorOffsets != null ? List<int>.from(priorOffsets) : <int>[];
    var codeUnitOffset = offsets.isEmpty ? 0 : offsets.last;
    if (codeUnitOffset > text.length) {
      offsets.clear();
      codeUnitOffset = 0;
    }
    final tail =
        codeUnitOffset == 0 ? text : text.substring(codeUnitOffset);
    for (final grapheme in tail.characters) {
      codeUnitOffset += grapheme.length;
      offsets.add(codeUnitOffset);
    }
    return offsets;
  }

  void _setThoughtSource(
    String next, {
    bool revealImmediately = false,
    bool preserveProgress = false,
  }) {
    final prevOffsets = preserveProgress ? _thoughtEndOffsets : null;
    _thoughtSource = next;
    _thoughtEndOffsets = _buildGraphemeEndOffsets(
      next,
      priorOffsets: prevOffsets,
    );
    if (revealImmediately || next.isEmpty) {
      _visibleThoughtChars = _thoughtEndOffsets.length.toDouble();
    } else if (!preserveProgress) {
      _visibleThoughtChars = 0.0;
    }
    _visibleThoughtCount.value =
        _visibleThoughtChars.ceil().clamp(0, _thoughtEndOffsets.length);
  }

  void _setExplanationSource(
    String next, {
    bool revealImmediately = false,
  }) {
    _explanationSource = next;
    _explanationEndOffsets = _buildGraphemeEndOffsets(next);
    if (revealImmediately || next.isEmpty) {
      _visibleExplanationChars = _explanationEndOffsets.length.toDouble();
    } else {
      _visibleExplanationChars = 0.0;
    }
    _visibleExplanationCount.value =
        _visibleExplanationChars.ceil().clamp(0, _explanationEndOffsets.length);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _visibleThoughtChars = _thoughtEndOffsets.length.toDouble();
      _visibleThoughtCount.value = _thoughtEndOffsets.length;
      _visibleExplanationChars = _explanationEndOffsets.length.toDouble();
      _visibleExplanationCount.value = _explanationEndOffsets.length;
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
    Color problemColor,
    double thinkingOpacity,
    double problemGlow,
  }) _computeVisualTargets() {
    final trimmedNotice = widget.noticeMessage?.trim() ?? '';
    final showNotice = !widget.isLoading && trimmedNotice.isNotEmpty;
    final isError = showNotice && widget.noticeType == AiBannerNoticeType.error;
    final isWarning =
        showNotice && widget.noticeType == AiBannerNoticeType.warning;
    final isProblem = isError || isWarning;

    final Color border;
    if (isError) {
      border = AppColors.danger.withValues(alpha: 0.48);
    } else if (isWarning) {
      border = AppColors.warning.withValues(alpha: 0.38);
    } else {
      border = AppColors.surfaceBorder;
    }

    final problemColor = isWarning ? AppColors.warning : AppColors.danger;
    final thinkingOpacity = widget.isLoading ? 1.0 : 0.0;
    final problemGlow =
        !widget.isLoading && isProblem ? (isError ? 0.18 : 0.12) : 0.0;

    return (
      border: border,
      problemColor: problemColor,
      thinkingOpacity: thinkingOpacity,
      problemGlow: problemGlow,
    );
  }

  void _animateVisualTargets() {
    final t = _stateCurve.value;
    final currentBorder =
        _borderColorTween.transform(t) ?? AppColors.surfaceBorder;
    final currentProblemColor =
        _problemGlowColorTween.transform(t) ?? AppColors.danger;
    final currentThinking = _thinkingOpacityTween.transform(t);
    final currentProblem = _problemGlowTween.transform(t);

    final next = _computeVisualTargets();
    if (currentBorder == next.border &&
        currentProblemColor == next.problemColor &&
        (currentThinking - next.thinkingOpacity).abs() < 0.001 &&
        (currentProblem - next.problemGlow).abs() < 0.001) {
      return;
    }

    _borderColorTween = ColorTween(begin: currentBorder, end: next.border);
    _problemGlowColorTween =
        ColorTween(begin: currentProblemColor, end: next.problemColor);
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
      _setThoughtSource(
        nextThought,
        revealImmediately: _reduceMotion || nextThought.isEmpty,
        preserveProgress: isPrefixExtension,
      );
      if (_visibleThoughtChars < _thoughtEndOffsets.length) {
        needsTicker = true;
      }
    }

    if (nextExplanation != _explanationSource) {
      _setExplanationSource(
        nextExplanation,
        revealImmediately:
            _reduceMotion || nextExplanation.isEmpty || widget.isLoading,
      );
      if (_visibleExplanationChars < _explanationEndOffsets.length) {
        needsTicker = true;
      }
    }

    if (widget.isLoading && _visibleThoughtChars < _thoughtEndOffsets.length) {
      needsTicker = true;
    }
    if (!widget.isLoading &&
        _visibleExplanationChars < _explanationEndOffsets.length) {
      needsTicker = true;
    }

    if (needsTicker && !_reduceMotion && !_typeTicker.isActive) {
      _lastTypeElapsed = null;
      _typeTicker.start();
    }
  }

  void _scheduleThoughtScrollToBottom() {
    if (_scrollSyncScheduled) return;
    _scrollSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollSyncScheduled = false;
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  void _onTypeTick(Duration elapsed) {
    final prev = _lastTypeElapsed;
    _lastTypeElapsed = elapsed;
    final rawDt =
        prev == null ? 1 / 60 : (elapsed - prev).inMicroseconds / 1000000.0;
    final dt = rawDt.clamp(1 / 240, 1 / 20);

    var stillTyping = false;

    final thoughtTotal = _thoughtEndOffsets.length;
    if (widget.isLoading && _visibleThoughtChars < thoughtTotal) {
      _visibleThoughtChars = math.min(
        thoughtTotal.toDouble(),
        _visibleThoughtChars + _thoughtCharsPerSec * dt,
      );
      final nextCount = _visibleThoughtChars.ceil().clamp(0, thoughtTotal);
      if (nextCount != _visibleThoughtCount.value) {
        _visibleThoughtCount.value = nextCount;
        if (_thoughtSource.isNotEmpty) {
          _scheduleThoughtScrollToBottom();
        }
      }
      if (_visibleThoughtChars < thoughtTotal) {
        stillTyping = true;
      }
    }

    final explanationTotal = _explanationEndOffsets.length;
    if (!widget.isLoading && _visibleExplanationChars < explanationTotal) {
      _visibleExplanationChars = math.min(
        explanationTotal.toDouble(),
        _visibleExplanationChars + _explanationCharsPerSec * dt,
      );
      final nextCount =
          _visibleExplanationChars.ceil().clamp(0, explanationTotal);
      if (nextCount != _visibleExplanationCount.value) {
        _visibleExplanationCount.value = nextCount;
      }
      if (_visibleExplanationChars < explanationTotal) {
        stillTyping = true;
      }
    }

    if (!stillTyping && _typeTicker.isActive) {
      _typeTicker.stop();
      _lastTypeElapsed = null;
    }
  }

  @override
  void didUpdateWidget(covariant AiStatusBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLoading != oldWidget.isLoading ||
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
    _visibleThoughtCount.dispose();
    _visibleExplanationCount.dispose();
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
    final showThought = widget.isLoading && widget.streamingThought.isNotEmpty;
    final trimmedNotice = widget.noticeMessage?.trim() ?? '';
    final showNotice = !widget.isLoading && trimmedNotice.isNotEmpty;
    final showExplanation = !showThought && widget.explanation.isNotEmpty;
    final isErrorNotice =
        showNotice && widget.noticeType == AiBannerNoticeType.error;
    const statusColor = AppColors.textSecondary;
    final statusLabel = widget.isWebSearching
        ? '웹에서 영양성분을 검색하고 있습니다...'
        : (showThought
            ? 'AI가 생각하고 있습니다...'
            : (!widget.hasFoods
                ? 'AI가 식단을 분석하고 있습니다...'
                : '수정 사항을 반영하고 있습니다...'));

    const indicatorColor = AppColors.primary;
    final Widget loadingIcon;
    if (widget.isWebSearching) {
      loadingIcon = const SpinningGlobeIcon(
        key: ValueKey('status_icon_web'),
        size: 15,
        strokeWidth: 1.9,
        color: indicatorColor,
      );
    } else {
      loadingIcon = const DotsScaleRotateIcon(
        key: ValueKey('status_icon_thinking'),
        size: 15,
        color: indicatorColor,
      );
    }

    final explanationStyle = AppTypography.caption.copyWith(
      color: isErrorNotice
          ? AppColors.danger.withValues(alpha: 0.85)
          : AppColors.textSecondary,
    );

    final Widget bodyContent;
    if (showThought) {
      bodyContent = ValueListenableBuilder<int>(
        key: const ValueKey('ai_thought_body'),
        valueListenable: _visibleThoughtCount,
        builder: (context, visibleCount, _) {
          final totalLen = _thoughtEndOffsets.length;
          final clamped = visibleCount.clamp(0, totalLen);
          final displayedThought = clamped == totalLen
              ? _thoughtSource
              : (clamped == 0
                  ? ''
                  : _thoughtSource.substring(
                      0,
                      _thoughtEndOffsets[clamped - 1],
                    ));
          return Text(
            displayedThought,
            key: const Key('ai_thought_stream_box'),
            style: AppTypography.caption.copyWith(
              color: AppColors.textMuted,
              height: 1.45,
            ),
          );
        },
      );
    } else if (showExplanation) {
      bodyContent = ValueListenableBuilder<int>(
        key: const ValueKey('ai_explanation_body'),
        valueListenable: _visibleExplanationCount,
        builder: (context, visibleCount, _) {
          final totalLen = _explanationEndOffsets.length;
          final clamped = visibleCount.clamp(0, totalLen);
          if (clamped >= totalLen) {
            return Text(
              _explanationSource,
              key: const Key('ai_explanation_box'),
              style: explanationStyle,
            );
          }
          final splitOffset =
              clamped == 0 ? 0 : _explanationEndOffsets[clamped - 1];
          final displayed = _explanationSource.substring(0, splitOffset);
          final remaining = _explanationSource.substring(splitOffset);
          // 미출력 뒷부분을 투명 텍스트로 유지해 타이핑 중 줄바꿈 높이 점프 방지
          return Text.rich(
            TextSpan(
              style: explanationStyle,
              children: [
                TextSpan(text: displayed),
                TextSpan(
                  text: remaining,
                  style: explanationStyle.copyWith(color: Colors.transparent),
                ),
              ],
            ),
            key: const Key('ai_explanation_box'),
          );
        },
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

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: bannerRadius,
        child: AnimatedBuilder(
          animation: _borderAnimation,
          builder: (context, child) {
            final t = _stateCurve.value;
            return CustomPaint(
              foregroundPainter: AiBannerBorderPainter(
                borderRadius: bannerRadius,
                phase: _glowController.value,
                borderColor:
                    _borderColorTween.transform(t) ?? AppColors.surfaceBorder,
                glowColor: AppColors.primary,
                problemGlowColor:
                    _problemGlowColorTween.transform(t) ?? AppColors.danger,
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
                    // 로딩 상태 행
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
                                    width: 16,
                                    height: 16,
                                    child: Center(
                                      child: AnimatedSwitcher(
                                        duration: AppMotion.fast,
                                        switchInCurve: AppMotion.standardCurve,
                                        switchOutCurve: AppMotion.standardCurve,
                                        child: loadingIcon,
                                      ),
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

                    // 오류/안내 행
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

                    // 완료 후 웹 검색 참고 배지
                    AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeInOutCubic,
                      alignment: Alignment.topLeft,
                      child: !widget.isLoading &&
                              !showNotice &&
                              showExplanation &&
                              widget.webSearchQueries.isNotEmpty
                          ? Padding(
                              key: const Key('ai_web_search_badge'),
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.xs2,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.public_rounded,
                                    size: 12,
                                    color: AppColors.accentBlue,
                                  ),
                                  const SizedBox(width: AppSpacing.xs2),
                                  Expanded(
                                    child: Text(
                                      '웹 검색 참고 · ${widget.webSearchQueries.first}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.caption.copyWith(
                                        fontSize: 11,
                                        color: AppColors.textMuted,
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
      ),
    );
  }
}
