import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

const int _minutesPerDay = 1440;

int _wrapIntMinutes(int minutes) =>
    ((minutes % _minutesPerDay) + _minutesPerDay) % _minutesPerDay;

double _wrapDoubleMinutes(double minutes) =>
    ((minutes % _minutesPerDay) + _minutesPerDay) % _minutesPerDay;

({String time, String meridiem}) _formatTimeLabel(
  int minutes,
  bool use24HourFormat,
) {
  final t = _wrapIntMinutes(minutes);
  final h = t ~/ 60;
  final m = (t % 60).toString().padLeft(2, '0');
  if (use24HourFormat) {
    return (time: '${h.toString().padLeft(2, '0')}:$m', meridiem: '');
  }
  final displayHour = h % 12 == 0 ? 12 : h % 12;
  return (time: '$displayHour:$m', meridiem: h < 12 ? 'AM' : 'PM');
}

/// 원통형 눈금 룰러를 드래그/플릭해 시간을 조절하는 모바일 최적화 타임 스크러버
/// - 던지기(관성)와 스텝 스냅을 단일 스프링 시뮬레이션으로 자연스럽게 연결
/// - 드래그/플릭 중 CustomPaint(repaint: _posNotifier)만 갱신해 리빌드 비용 최소화
/// - 상단 롤링 숫자 리드아웃 + 상하 페이드 윈도우 + 스텝/정시 햅틱 피드백
class TimeScrubber extends StatefulWidget {
  const TimeScrubber({
    super.key,
    required this.minutes,
    required this.onChanged,
    this.onScrubbingChanged,
    this.stepMinutes = 15,
    this.momentum = 50.0,
    this.use24HourFormat = false,
    this.pxPerMinute = 2.0,
    this.borderRadius = 14.0,
    this.fadeColor = AppColors.surface,
  })  : assert(stepMinutes > 0),
        assert(pxPerMinute > 0);

  final int minutes;
  final ValueChanged<int> onChanged;
  final ValueChanged<int>? onScrubbingChanged;
  final int stepMinutes;
  final double momentum;
  final bool use24HourFormat;
  final double pxPerMinute;
  final double borderRadius;
  final Color fadeColor;

  @override
  State<TimeScrubber> createState() => _TimeScrubberState();
}

class _TimeScrubberState extends State<TimeScrubber>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final ValueNotifier<double> _posNotifier;
  late final ValueNotifier<int> _displayMinutesNotifier;

  late double _pos;
  double _vel = 0.0;
  late double _to;
  Duration? _lastTickElapsed;
  bool _isDragging = false;
  late int _lastStepIndex;
  List<TextPainter>? _hourPainters;
  bool? _lastHourFormat;
  TextScaler? _lastTextScaler;

  List<TextPainter> _ensureHourPainters(TextScaler textScaler) {
    if (_hourPainters != null &&
        _lastHourFormat == widget.use24HourFormat &&
        _lastTextScaler == textScaler) {
      return _hourPainters!;
    }
    _disposeHourPainters();
    final style = AppTypography.caption.copyWith(
      fontSize: 10,
      fontWeight: FontWeight.w500,
      color: AppColors.textSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    _lastHourFormat = widget.use24HourFormat;
    _lastTextScaler = textScaler;
    return _hourPainters = List<TextPainter>.generate(24, (hour) {
      final label = widget.use24HourFormat
          ? hour.toString().padLeft(2, '0')
          : '${hour % 12 == 0 ? 12 : hour % 12} ${hour < 12 ? 'AM' : 'PM'}';
      return TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
    });
  }

  void _disposeHourPainters() {
    final painters = _hourPainters;
    if (painters == null) return;
    for (final tp in painters) {
      tp.dispose();
    }
    _hourPainters = null;
  }

  @override
  void initState() {
    super.initState();
    final initial = _wrapIntMinutes(widget.minutes);
    _pos = initial.toDouble();
    _to = _pos;
    _lastStepIndex = (_pos / widget.stepMinutes).floor();
    _posNotifier = ValueNotifier<double>(_pos);
    _displayMinutesNotifier = ValueNotifier<int>(initial);
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant TimeScrubber oldWidget) {
    super.didUpdateWidget(oldWidget);
    final incoming = _wrapIntMinutes(widget.minutes);
    final currentRounded = _wrapIntMinutes(_pos.round());
    if (!_isDragging && !_ticker.isActive && incoming != currentRounded) {
      _pos = incoming.toDouble();
      _to = _pos;
      _vel = 0.0;
      _lastStepIndex = (_pos / widget.stepMinutes).floor();
      _posNotifier.value = _pos;
      _displayMinutesNotifier.value = incoming;
    } else if (oldWidget.stepMinutes != widget.stepMinutes) {
      _lastStepIndex = (_pos / widget.stepMinutes).floor();
    }
  }

  @override
  void dispose() {
    _disposeHourPainters();
    _ticker.dispose();
    _posNotifier.dispose();
    _displayMinutesNotifier.dispose();
    super.dispose();
  }

  void _stopTicker() {
    if (_ticker.isActive) {
      _ticker.stop();
    }
    _lastTickElapsed = null;
  }

  void _startTicker() {
    if (_ticker.isActive) return;
    _lastTickElapsed = null;
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final prev = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    final dt = prev == null
        ? 1.0
        : ((elapsed - prev).inMicroseconds / 16666.67).clamp(0.0, 2.5);

    _vel += ((_to - _pos) * 0.022 - _vel * 0.26) * dt;
    final nextPos = _pos + _vel * dt;

    if ((_to - nextPos).abs() < 0.01 && _vel.abs() < 0.01) {
      _vel = 0.0;
      _applyPosition(_to, emitScrubbing: false);
      _stopTicker();
      widget.onChanged(_wrapIntMinutes(_to.round()));
      return;
    }

    _applyPosition(nextPos, emitScrubbing: true);
  }

  void _applyPosition(double nextPos, {required bool emitScrubbing}) {
    _pos = nextPos;
    _posNotifier.value = nextPos;

    final rounded = _wrapIntMinutes(nextPos.round());
    if (rounded != _displayMinutesNotifier.value) {
      _displayMinutesNotifier.value = rounded;
      if (emitScrubbing) {
        widget.onScrubbingChanged?.call(rounded);
      }
    }

    final step = widget.stepMinutes;
    final stepIndex = (nextPos / step).floor();
    if (stepIndex != _lastStepIndex) {
      _lastStepIndex = stepIndex;
      if (_wrapIntMinutes(stepIndex * step) % 60 == 0) {
        HapticFeedback.lightImpact();
      } else {
        HapticFeedback.selectionClick();
      }
    }
  }

  void _goTo(double target, double initialVelocity) {
    _to = target;
    _vel = initialVelocity;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _vel = 0.0;
      _stopTicker();
      _applyPosition(target, emitScrubbing: false);
      widget.onChanged(_wrapIntMinutes(target.round()));
      return;
    }
    _startTicker();
  }

  void _handleDragStart(DragStartDetails details) {
    _stopTicker();
    _isDragging = true;
    _vel = 0.0;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final dx = details.primaryDelta ?? 0.0;
    if (dx == 0.0) return;
    // 왼쪽으로 드래그할수록 미래(더 늦은 시간)로 이동
    final dm = -dx / widget.pxPerMinute;
    _applyPosition(_pos + dm, emitScrubbing: true);
  }

  void _handleDragEnd(DragEndDetails details) {
    _isDragging = false;
    final pxPerSec = details.primaryVelocity ?? 0.0;
    // px/s -> minutes / (16.67ms frame)
    final v = ((-pxPerSec / widget.pxPerMinute) * (16.67 / 1000.0))
        .clamp(-14.0, 14.0)
        .toDouble();
    final step = widget.stepMinutes;
    final carry = 6.0 + (widget.momentum.clamp(0.0, 100.0) / 100.0) * 30.0;
    final land = ((_pos + v * carry) / step).round() * step;
    _goTo(land.toDouble(), v * 0.6);
  }

  void _handleDragCancel() {
    if (!_isDragging) return;
    _isDragging = false;
    final step = widget.stepMinutes;
    final land = (_pos / step).round() * step;
    _goTo(land.toDouble(), 0.0);
  }

  void _stepBy(int deltaSteps) {
    final step = widget.stepMinutes;
    final base = (_to / step).round() * step;
    _goTo((base + deltaSteps * step).toDouble(), 0.0);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _displayMinutesNotifier,
      builder: (context, displayMinutes, rulerChild) {
        final formatted = _formatTimeLabel(
          displayMinutes,
          widget.use24HourFormat,
        );
        final nextFormatted = _formatTimeLabel(
          displayMinutes + widget.stepMinutes,
          widget.use24HourFormat,
        );
        final prevFormatted = _formatTimeLabel(
          displayMinutes - widget.stepMinutes,
          widget.use24HourFormat,
        );
        String formatSemantic(({String time, String meridiem}) label) =>
            label.meridiem.isEmpty
                ? label.time
                : '${label.time} ${label.meridiem}';
        return Semantics(
          slider: true,
          value: formatSemantic(formatted),
          increasedValue: formatSemantic(nextFormatted),
          decreasedValue: formatSemantic(prevFormatted),
          onIncrease: () => _stepBy(1),
          onDecrease: () => _stepBy(-1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _TimeReadout(
                key: const Key('time_scrubber_readout'),
                time: formatted.time,
                meridiem: formatted.meridiem,
                fadeColor: widget.fadeColor,
              ),
              const SizedBox(height: 8),
              rulerChild!,
            ],
          ),
        );
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: _handleDragStart,
        onHorizontalDragUpdate: _handleDragUpdate,
        onHorizontalDragEnd: _handleDragEnd,
        onHorizontalDragCancel: _handleDragCancel,
        child: Container(
          height: 58,
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _TimeRulerPainter(
                position: _posNotifier,
                pxPerMinute: widget.pxPerMinute,
                hourPainters: _ensureHourPainters(MediaQuery.textScalerOf(context)),
                tickColor: AppColors.textPrimary,
                markerColor: AppColors.primary,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

class _TimeReadout extends StatelessWidget {
  const _TimeReadout({
    super.key,
    required this.time,
    required this.meridiem,
    required this.fadeColor,
  });

  final String time;
  final String meridiem;
  final Color fadeColor;

  @override
  Widget build(BuildContext context) {
    const fontSize = 28.0;
    const readoutHeight = fontSize * 1.65;
    final textStyle = AppTypography.metricMedium.copyWith(
      fontSize: fontSize,
      height: 1.2,
      color: AppColors.textPrimary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final children = <Widget>[];
    for (var i = 0; i < time.length; i++) {
      final ch = time[i];
      if (ch == ':') {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: Text(':', style: textStyle),
          ),
        );
      } else {
        final placeKey = ValueKey<int>(time.length - i);
        children.add(
          _RollingDigit(
            key: placeKey,
            digit: int.tryParse(ch) ?? 0,
            style: textStyle,
            fadeColor: fadeColor,
          ),
        );
      }
    }

    return SizedBox(
      height: readoutHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: children,
          ),
          if (meridiem.isNotEmpty) ...[
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                meridiem,
                style: AppTypography.label.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RollingDigit extends StatefulWidget {
  const _RollingDigit({
    super.key,
    required this.digit,
    required this.style,
    required this.fadeColor,
  });

  final int digit;
  final TextStyle style;
  final Color fadeColor;

  @override
  State<_RollingDigit> createState() => _RollingDigitState();
}

class _RollingDigitState extends State<_RollingDigit>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curve;
  late double _fromOffset;
  late double _toOffset;

  double get _fontSize => widget.style.fontSize ?? 28.0;
  double get _cellHeight => _fontSize * 1.5;
  double get _windowHeight => _fontSize * 1.65;
  double get _digitWidth => _fontSize * 0.62;

  @override
  void initState() {
    super.initState();
    _toOffset = -widget.digit * _cellHeight;
    _fromOffset = _toOffset;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 210),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed ||
            status == AnimationStatus.dismissed) {
          if (mounted) setState(() {});
        }
      });
    _curve = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  }

  @override
  void didUpdateWidget(covariant _RollingDigit oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newTarget = -widget.digit * _cellHeight;
    if (oldWidget.digit == widget.digit) {
      _toOffset = newTarget;
      if (!_controller.isAnimating) _fromOffset = newTarget;
      return;
    }

    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _controller.stop();
      _fromOffset = newTarget;
      _toOffset = newTarget;
      return;
    }

    final currentOffset = _controller.isAnimating
        ? _fromOffset + (_toOffset - _fromOffset) * _curve.value
        : -oldWidget.digit * _cellHeight;
    _fromOffset = currentOffset;
    _toOffset = newTarget;
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cellHeight = _cellHeight;
    final windowHeight = _windowHeight;
    final digitWidth = _digitWidth;

    if (!_controller.isAnimating) {
      return SizedBox(
        width: digitWidth,
        height: windowHeight,
        child: Center(
          child: Text('${widget.digit}', style: widget.style),
        ),
      );
    }

    final fadeColor = widget.fadeColor;
    final fadeTransparent = fadeColor.withValues(alpha: 0.0);

    return SizedBox(
      width: digitWidth,
      height: windowHeight,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedBuilder(
              animation: _curve,
              builder: (context, child) {
                final offsetY =
                    _fromOffset + (_toOffset - _fromOffset) * _curve.value;
                return Positioned(
                  left: 0,
                  right: 0,
                  top: (windowHeight - cellHeight) / 2 + offsetY,
                  child: child!,
                );
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var n = 0; n < 10; n++)
                    SizedBox(
                      height: cellHeight,
                      child: Center(
                        child: Text('$n', style: widget.style),
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 7,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [fadeColor, fadeTransparent],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 7,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [fadeColor, fadeTransparent],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeRulerPainter extends CustomPainter {
  const _TimeRulerPainter({
    required this.position,
    required this.pxPerMinute,
    required this.hourPainters,
    required this.tickColor,
    required this.markerColor,
  }) : super(repaint: position);

  final ValueNotifier<double> position;
  final double pxPerMinute;
  final List<TextPainter> hourPainters;
  final Color tickColor;
  final Color markerColor;

  @override
  void paint(Canvas canvas, Size size) {
    final pos = position.value;
    final centerX = size.width / 2;
    final halfWidth = math.max(1.0, (size.width - 28.0) / 2);
    final spanMinutes = halfWidth / pxPerMinute + 10.0;

    final startTick = ((pos - spanMinutes) / 5.0).ceil() * 5;
    final endTick = (pos + spanMinutes).floor();
    const tickTop = 10.0;

    final paint = Paint()..strokeCap = StrokeCap.round;

    for (var m = startTick; m <= endTick; m += 5) {
      final x = (m - pos) * pxPerMinute;
      final ratio = (x.abs() / halfWidth).clamp(0.0, 1.0);
      final falloff = (1.0 - ratio * ratio).clamp(0.0, 1.0);

      final wrapped = _wrapDoubleMinutes(m.toDouble()).round() % _minutesPerDay;
      final isHour = wrapped % 60 == 0;
      final isQuarter = !isHour && wrapped % 15 == 0;

      final baseHeight = isHour ? 22.0 : (isQuarter ? 15.0 : 9.0);
      final tickHeight = baseHeight * (0.55 + 0.45 * falloff);
      final tickAlpha = (0.18 + 0.82 * falloff).clamp(0.0, 1.0);

      paint
        ..color = tickColor.withValues(alpha: tickAlpha * (isHour ? 0.92 : 0.62))
        ..strokeWidth = isHour ? 1.7 : (isQuarter ? 1.25 : 1.0);

      final drawX = centerX + x;
      canvas.drawLine(
        Offset(drawX, tickTop),
        Offset(drawX, tickTop + tickHeight),
        paint,
      );

      if (isHour) {
        final hourIndex = (wrapped ~/ 60) % 24;
        final tp = hourPainters[hourIndex];
        final labelOpacity = (0.15 + 0.85 * falloff).clamp(0.0, 1.0);
        canvas.saveLayer(
          Rect.fromLTWH(
            drawX - tp.width / 2 - 1,
            size.height - tp.height - 7,
            tp.width + 2,
            tp.height + 2,
          ),
          Paint()..color = Color.fromRGBO(255, 255, 255, labelOpacity),
        );
        tp.paint(
          canvas,
          Offset(drawX - tp.width / 2, size.height - tp.height - 6),
        );
        canvas.restore();
      }
    }

    // 중앙 고정 마커 라인
    final markerPaint = Paint()
      ..color = markerColor
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(centerX, 6),
      Offset(centerX, 36),
      markerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _TimeRulerPainter oldDelegate) {
    return oldDelegate.pxPerMinute != pxPerMinute ||
        !identical(oldDelegate.hourPainters, hourPainters) ||
        oldDelegate.tickColor != tickColor ||
        oldDelegate.markerColor != markerColor ||
        oldDelegate.position != position;
  }
}
