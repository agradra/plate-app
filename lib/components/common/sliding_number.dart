import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

enum _TokenType {
  sign,
  digit,
  sep,
  dot,
}

class _NumberToken {
  const _NumberToken({
    required this.key,
    required this.type,
    required this.digit,
    required this.char,
    required this.place,
  });

  final String key;
  final _TokenType type;
  final int digit;
  final String char;
  final int place;
}

class _SlotEntry {
  _SlotEntry({
    required this.token,
    required this.isExiting,
  });

  _NumberToken token;
  bool isExiting;
}

/// 자릿수별 세로 오도미터 롤링 + 자릿수 추가·제거 폭/슬라이드 트랜지션을 지원하는 숫자 컴포넌트
class SlidingNumber extends StatefulWidget {
  const SlidingNumber({
    super.key,
    required this.value,
    this.decimalPlaces = 0,
    this.thousandSeparator = ',',
    this.prefix = '',
    this.suffix = '',
    this.style,
    this.prefixStyle,
    this.suffixStyle,
    this.duration = const Duration(milliseconds: 440),
    this.staggerStep = const Duration(milliseconds: 18),
    this.semanticsLabel,
  }) : assert(decimalPlaces >= 0);

  final num value;
  final int decimalPlaces;
  final String thousandSeparator;
  final String prefix;
  final String suffix;
  final TextStyle? style;
  final TextStyle? prefixStyle;
  final TextStyle? suffixStyle;
  final Duration duration;
  final Duration staggerStep;
  final String? semanticsLabel;

  @override
  State<SlidingNumber> createState() => _SlidingNumberState();
}

class _SlidingNumberState extends State<SlidingNumber> {
  static const Cubic _overshootCurve = Cubic(0.22, 1.08, 0.36, 1.0);

  late double _normalizedValue;
  int _trend = 1;
  bool _animateNewSlots = false;
  final List<_SlotEntry> _slots = [];
  late String _formattedText;

  @override
  void initState() {
    super.initState();
    _normalizedValue = _normalize(widget.value);
    final initialTokens = _tokenize(_normalizedValue);
    _formattedText = initialTokens.map((t) => t.char).join();
    for (final token in initialTokens) {
      _slots.add(_SlotEntry(token: token, isExiting: false));
    }
  }

  @override
  void didUpdateWidget(covariant SlidingNumber oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextValue = _normalize(widget.value);
    final configChanged = oldWidget.decimalPlaces != widget.decimalPlaces ||
        oldWidget.thousandSeparator != widget.thousandSeparator;

    if (nextValue != _normalizedValue) {
      _animateNewSlots = true;
      _trend = nextValue > _normalizedValue ? 1 : -1;
      _normalizedValue = nextValue;
      _syncSlots(_tokenize(nextValue));
    } else if (configChanged) {
      _animateNewSlots = true;
      _syncSlots(_tokenize(nextValue));
    }
  }

  double _normalize(num raw) {
    final d = raw.toDouble();
    if (!d.isFinite) return 0.0;
    if (widget.decimalPlaces == 0) {
      return d.roundToDouble();
    }
    final factor = math.pow(10, widget.decimalPlaces).toDouble();
    return (d * factor).roundToDouble() / factor;
  }

  List<_NumberToken> _tokenize(double value) {
    final isNegative = value < 0;
    final absValue = value.abs();
    final fixed = absValue.toStringAsFixed(widget.decimalPlaces);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final fracPart = parts.length > 1 ? parts[1] : '';

    final result = <_NumberToken>[];
    if (isNegative) {
      result.add(
        _NumberToken(
          key: 'sign',
          type: _TokenType.sign,
          digit: 0,
          char: '-',
          place: intPart.length,
        ),
      );
    }

    final intLen = intPart.length;
    for (var i = 0; i < intLen; i++) {
      final placeFromRight = intLen - 1 - i;
      final ch = intPart[i];
      result.add(
        _NumberToken(
          key: 'd-$placeFromRight',
          type: _TokenType.digit,
          digit: int.parse(ch),
          char: ch,
          place: placeFromRight,
        ),
      );
      if (widget.thousandSeparator.isNotEmpty &&
          placeFromRight > 0 &&
          placeFromRight % 3 == 0) {
        result.add(
          _NumberToken(
            key: 's-$placeFromRight',
            type: _TokenType.sep,
            digit: 0,
            char: widget.thousandSeparator,
            place: placeFromRight,
          ),
        );
      }
    }

    if (widget.decimalPlaces > 0 && fracPart.isNotEmpty) {
      result.add(
        const _NumberToken(
          key: 'dot',
          type: _TokenType.dot,
          digit: 0,
          char: '.',
          place: 0,
        ),
      );
      for (var i = 0; i < fracPart.length; i++) {
        final ch = fracPart[i];
        result.add(
          _NumberToken(
            key: 'f-$i',
            type: _TokenType.digit,
            digit: int.parse(ch),
            char: ch,
            place: i,
          ),
        );
      }
    }

    return result;
  }

  void _syncSlots(List<_NumberToken> nextTokens) {
    _formattedText = nextTokens.map((t) => t.char).join();

    final reduceMotion =
        mounted && MediaQuery.maybeDisableAnimationsOf(context) == true;
    if (reduceMotion) {
      _slots
        ..clear()
        ..addAll(nextTokens.map((t) => _SlotEntry(token: t, isExiting: false)));
      return;
    }

    final nextKeys = {for (final t in nextTokens) t.key};
    final existingMap = <String, _SlotEntry>{
      for (final slot in _slots) slot.token.key: slot,
    };

    final merged = <_SlotEntry>[];
    final addedKeys = <String>{};

    // 기존 슬롯 중 빠지는 항목은 기존 상대 위치에 exiting 상태로 유지
    var nextCursor = 0;
    for (final existing in _slots) {
      final key = existing.token.key;
      if (!nextKeys.contains(key)) {
        existing.isExiting = true;
        merged.add(existing);
        addedKeys.add(key);
        continue;
      }

      while (nextCursor < nextTokens.length &&
          nextTokens[nextCursor].key != key) {
        final incoming = nextTokens[nextCursor];
        if (!addedKeys.contains(incoming.key)) {
          final reused = existingMap[incoming.key];
          if (reused != null) {
            reused.token = incoming;
            reused.isExiting = false;
            merged.add(reused);
          } else {
            merged.add(_SlotEntry(token: incoming, isExiting: false));
          }
          addedKeys.add(incoming.key);
        }
        nextCursor++;
      }

      if (!addedKeys.contains(key)) {
        final target = nextTokens[nextCursor];
        existing.token = target;
        existing.isExiting = false;
        merged.add(existing);
        addedKeys.add(key);
        nextCursor++;
      }
    }

    while (nextCursor < nextTokens.length) {
      final incoming = nextTokens[nextCursor];
      if (!addedKeys.contains(incoming.key)) {
        final reused = existingMap[incoming.key];
        if (reused != null) {
          reused.token = incoming;
          reused.isExiting = false;
          merged.add(reused);
        } else {
          merged.add(_SlotEntry(token: incoming, isExiting: false));
        }
        addedKeys.add(incoming.key);
      }
      nextCursor++;
    }

    _slots
      ..clear()
      ..addAll(merged);
  }

  void _handleSlotExited(String key) {
    if (!mounted) return;
    final idx = _slots.indexWhere((s) => s.token.key == key && s.isExiting);
    if (idx == -1) return;
    setState(() {
      _slots.removeAt(idx);
    });
  }

  static final Map<Object, Size> _charSizeCache = <Object, Size>{};

  Size _measureChar(
    String text,
    TextStyle style,
    TextScaler textScaler,
    TextDirection textDirection,
    TextHeightBehavior? textHeightBehavior,
  ) {
    final cacheKey =
        (text, style, textScaler, textDirection, textHeightBehavior);
    final cached = _charSizeCache[cacheKey];
    if (cached != null) return cached;

    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
      textHeightBehavior: textHeightBehavior,
      maxLines: 1,
    )..layout();
    final size = painter.size;
    painter.dispose();

    if (_charSizeCache.length >= 128) {
      _charSizeCache.clear();
    }
    _charSizeCache[cacheKey] = size;
    return size;
  }

  @override
  Widget build(BuildContext context) {
    final defaultTextStyle = DefaultTextStyle.of(context);
    final textHeightBehavior = defaultTextStyle.textHeightBehavior ??
        DefaultTextHeightBehavior.maybeOf(context);
    final baseStyle = defaultTextStyle.style
        .merge(widget.style ?? AppTypography.body)
        .copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        );
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final digitSize = _measureChar(
      '8',
      baseStyle,
      textScaler,
      textDirection,
      textHeightBehavior,
    );
    final cellHeight = digitSize.height;
    final digitWidth = digitSize.width;

    final resolvedPrefixStyle = widget.prefixStyle ?? baseStyle;
    final resolvedSuffixStyle = widget.suffixStyle ??
        baseStyle.copyWith(
          fontSize: (baseStyle.fontSize ?? 14.0) * 0.78,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        );

    final computedLabel = widget.semanticsLabel ??
        '${widget.prefix}$_formattedText${widget.suffix}';

    return Semantics(
      label: computedLabel,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (widget.prefix.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 1),
                child: Text(widget.prefix, style: resolvedPrefixStyle),
              ),
            ClipRect(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  for (final slot in _slots)
                    _TokenSlotWidget(
                      key: ValueKey(slot.token.key),
                      token: slot.token,
                      isExiting: slot.isExiting,
                      animateEnter: _animateNewSlots,
                      trend: _trend,
                      digitWidth: digitWidth,
                      cellHeight: cellHeight,
                      charWidth: slot.token.type == _TokenType.digit
                          ? digitWidth
                          : _measureChar(
                              slot.token.char,
                              baseStyle,
                              textScaler,
                              textDirection,
                              textHeightBehavior,
                            ).width,
                      style: baseStyle,
                      digitDuration: widget.duration,
                      staggerStep: widget.staggerStep,
                      digitCurve: _overshootCurve,
                      disableAnimations: disableAnimations,
                      onExited: () => _handleSlotExited(slot.token.key),
                    ),
                ],
              ),
            ),
            if (widget.suffix.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 2),
                child: Text(widget.suffix, style: resolvedSuffixStyle),
              ),
          ],
        ),
      ),
    );
  }
}

class _TokenSlotWidget extends StatefulWidget {
  const _TokenSlotWidget({
    super.key,
    required this.token,
    required this.isExiting,
    required this.animateEnter,
    required this.trend,
    required this.digitWidth,
    required this.cellHeight,
    required this.charWidth,
    required this.style,
    required this.digitDuration,
    required this.staggerStep,
    required this.digitCurve,
    required this.disableAnimations,
    required this.onExited,
  });

  final _NumberToken token;
  final bool isExiting;
  final bool animateEnter;
  final int trend;
  final double digitWidth;
  final double cellHeight;
  final double charWidth;
  final TextStyle style;
  final Duration digitDuration;
  final Duration staggerStep;
  final Curve digitCurve;
  final bool disableAnimations;
  final VoidCallback onExited;

  @override
  State<_TokenSlotWidget> createState() => _TokenSlotWidgetState();
}

class _TokenSlotWidgetState extends State<_TokenSlotWidget>
    with SingleTickerProviderStateMixin {
  static const Duration _enterDuration = Duration(milliseconds: 380);
  static const Duration _exitDuration = Duration(milliseconds: 320);

  late final AnimationController _slotController;
  late final CurvedAnimation _slotCurve;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _slotController = AnimationController(
      vsync: this,
      duration: _enterDuration,
      value: 1.0,
    );
    _slotCurve = CurvedAnimation(
      parent: _slotController,
      curve: Curves.easeOutCubic,
    );
    _slotController.addStatusListener(_handleStatusChanged);

    if (widget.animateEnter && !widget.disableAnimations) {
      _runEnter();
    }
  }

  void _runEnter() {
    _delayTimer?.cancel();
    if (widget.disableAnimations) {
      _slotController.value = 1.0;
      return;
    }
    _slotController.duration = _enterDuration;
    _slotController.value = 0.0;
    final delay = widget.staggerStep * math.min(widget.token.place, 5);
    if (delay == Duration.zero) {
      _slotController.forward();
    } else {
      _delayTimer = Timer(delay, () {
        if (mounted && !widget.isExiting) {
          _slotController.forward();
        }
      });
    }
  }

  void _runExit() {
    _delayTimer?.cancel();
    if (widget.disableAnimations) {
      widget.onExited();
      return;
    }
    if (_slotController.value <= 0.0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.isExiting) {
          widget.onExited();
        }
      });
      return;
    }
    _slotController.duration = _exitDuration;
    final delay = widget.staggerStep * math.min(widget.token.place, 5);
    if (delay == Duration.zero) {
      _slotController.reverse();
    } else {
      _delayTimer = Timer(delay, () {
        if (mounted && widget.isExiting) {
          _slotController.reverse();
        }
      });
    }
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && widget.isExiting) {
      widget.onExited();
    }
  }

  @override
  void didUpdateWidget(covariant _TokenSlotWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.disableAnimations) {
      _delayTimer?.cancel();
      if (widget.isExiting) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.isExiting) {
            widget.onExited();
          }
        });
      } else {
        _slotController.value = 1.0;
      }
      return;
    }

    if (widget.isExiting != oldWidget.isExiting) {
      if (widget.isExiting) {
        _runExit();
      } else {
        _delayTimer?.cancel();
        _slotController.duration = _enterDuration;
        _slotController.forward();
      }
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _slotController.removeStatusListener(_handleStatusChanged);
    _slotCurve.dispose();
    _slotController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.token.type == _TokenType.digit
        ? _RollingDigitWidget(
            digit: widget.token.digit,
            place: widget.token.place,
            digitWidth: widget.digitWidth,
            cellHeight: widget.cellHeight,
            style: widget.style,
            duration: widget.digitDuration,
            staggerStep: widget.staggerStep,
            curve: widget.digitCurve,
            disableAnimations: widget.disableAnimations,
          )
        : SizedBox(
            width: widget.charWidth,
            height: widget.cellHeight,
            child: Center(
              child: Text(
                widget.token.char,
                style: widget.style,
                maxLines: 1,
                softWrap: false,
              ),
            ),
          );

    return AnimatedBuilder(
      animation: _slotCurve,
      builder: (context, innerChild) {
        final t = _slotCurve.value.clamp(0.0, 1.0);
        final u = 1.0 - t;
        final widthFactor = (t * 1.35).clamp(0.0, 1.0);
        final opacity = (t * 1.25).clamp(0.0, 1.0);
        final travel = (widget.isExiting ? -widget.trend : widget.trend) *
            1.05 *
            widget.cellHeight;
        final dy = u * travel;

        return SizedBox(
          width: widget.charWidth * widthFactor,
          height: widget.cellHeight,
          child: ClipRect(
            child: Opacity(
              opacity: opacity,
              child: Transform.translate(
                offset: Offset(0, dy),
                child: OverflowBox(
                  minWidth: widget.charWidth,
                  maxWidth: widget.charWidth,
                  minHeight: widget.cellHeight,
                  maxHeight: widget.cellHeight,
                  alignment: Alignment.center,
                  child: innerChild,
                ),
              ),
            ),
          ),
        );
      },
      child: child,
    );
  }
}

class _RollingDigitWidget extends StatefulWidget {
  const _RollingDigitWidget({
    required this.digit,
    required this.place,
    required this.digitWidth,
    required this.cellHeight,
    required this.style,
    required this.duration,
    required this.staggerStep,
    required this.curve,
    required this.disableAnimations,
  });

  final int digit;
  final int place;
  final double digitWidth;
  final double cellHeight;
  final TextStyle style;
  final Duration duration;
  final Duration staggerStep;
  final Curve curve;
  final bool disableAnimations;

  @override
  State<_RollingDigitWidget> createState() => _RollingDigitWidgetState();
}

class _RollingDigitWidgetState extends State<_RollingDigitWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;
  late Animation<double> _digitAnimation;
  late double _currentDigit;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _currentDigit = widget.digit.toDouble();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
    );
    _digitAnimation = AlwaysStoppedAnimation(_currentDigit);
  }

  @override
  void didUpdateWidget(covariant _RollingDigitWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }

    if (widget.disableAnimations) {
      _delayTimer?.cancel();
      _currentDigit = widget.digit.toDouble();
      _digitAnimation = AlwaysStoppedAnimation(_currentDigit);
      _controller.stop();
      return;
    }

    if (oldWidget.digit != widget.digit) {
      final from = _digitAnimation.value;
      _currentDigit = widget.digit.toDouble();
      _delayTimer?.cancel();
      _controller.stop();
      _controller.value = 0.0;
      _digitAnimation = Tween<double>(
        begin: from,
        end: _currentDigit,
      ).animate(_curved);

      final delay = widget.staggerStep * math.min(widget.place, 5);
      if (delay == Duration.zero) {
        _controller.forward(from: 0.0);
      } else {
        _delayTimer = Timer(delay, () {
          if (mounted) {
            _controller.forward(from: 0.0);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.digitWidth,
      height: widget.cellHeight,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _digitAnimation,
          builder: (context, child) {
            final offset = -_digitAnimation.value * widget.cellHeight;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: offset,
                  child: child!,
                ),
              ],
            );
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var d = 0; d < 10; d++)
                SizedBox(
                  width: widget.digitWidth,
                  height: widget.cellHeight,
                  child: Center(
                    child: Text(
                      '$d',
                      style: widget.style,
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
