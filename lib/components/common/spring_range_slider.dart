import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../utils/input_formatters.dart';

enum _EditMode { min, max, both }

class _SpringState {
  _SpringState({
    required double value,
    required this.stiffness,
    required this.damping,
  })  : x = value,
        target = value;

  double x;
  double v = 0.0;
  double target;
  final double stiffness;
  final double damping;

  void step(double dt) {
    final a = -stiffness * (x - target) - damping * v;
    v += a * dt;
    x += v * dt;
  }

  void snapTo(double value) {
    x = value;
    target = value;
    v = 0.0;
  }

  bool isSettled({double posEps = 0.004, double velEps = 0.02}) {
    return (x - target).abs() <= posEps && v.abs() <= velEps;
  }
}

/// 스프링 물리 + 속도 기반 기울기(tilt) 말풍선 + 두 말풍선 자동 병합 애니메이션을
/// 제공하는 모바일 최적화 듀얼 썸 범위 슬라이더
class SpringRangeSlider extends StatefulWidget {
  const SpringRangeSlider({
    super.key,
    required this.min,
    required this.max,
    required this.values,
    this.step = 1.0,
    this.minGap = 0.0,
    this.enabled = true,
    this.activeColor,
    this.trackColor,
    this.thumbColor,
    this.tooltipBackgroundColor,
    this.tooltipTextColor,
    this.valueFormatter,
    this.mergedFormatter,
    this.onChanged,
    this.onChangeEnd,
    this.editable = true,
    this.unit = '',
    this.maxInputLimit,
    this.minInputKey,
    this.maxInputKey,
  });

  final double min;
  final double max;
  final RangeValues values;
  final double step;
  final double minGap;
  final bool enabled;
  final Color? activeColor;
  final Color? trackColor;
  final Color? thumbColor;
  final Color? tooltipBackgroundColor;
  final Color? tooltipTextColor;
  final String Function(double value, bool isMax)? valueFormatter;
  final String Function(String minText, String maxText)? mergedFormatter;
  final ValueChanged<RangeValues>? onChanged;
  final ValueChanged<RangeValues>? onChangeEnd;
  final bool editable;
  final String unit;
  final double? maxInputLimit;
  final Key? minInputKey;
  final Key? maxInputKey;

  @override
  State<SpringRangeSlider> createState() => _SpringRangeSliderState();
}

class _SpringRangeSliderState extends State<SpringRangeSlider>
    with TickerProviderStateMixin {
  static const double _totalHeight = 68.0;
  static const double _horizontalInset = 12.0;
  static const double _trackCenterY = 52.0;
  static const double _tooltipBottomY = 38.0;
  static const double _tooltipPadH = 8.0;
  static const double _tooltipPadV = 3.0;
  static const double _tooltipRadius = 9.0;
  static const double _mergeGap = 10.0;
  static const double _thumbBaseRadius = 11.0;
  static const double _thumbPressedScale = 1.22;
  static const double _editPillHeight = 30.0;
  static const double _editPillRadius = 12.0;

  late final _SpringState _va;
  late final _SpringState _vb;
  late final _SpringState _mergeSpring;
  late final _SpringState _scaleA;
  late final _SpringState _scaleB;

  late final Ticker _ticker;
  final ValueNotifier<int> _repaintNotifier = ValueNotifier<int>(0);
  Duration _lastElapsed = Duration.zero;
  double _lastTrackWidth = 280.0;

  // 드래그 상태 (겹친 썸일 때 첫 이동 방향으로 선택 지연)
  bool _isDragging = false;
  bool _dragPending = false;
  bool _dragIsA = false;
  double _dragAnchorX = 0.0;

  // 인라인 숫자 편집 상태
  _EditMode? _editingMode;
  late final TextEditingController _minEditCtrl;
  late final TextEditingController _maxEditCtrl;
  final FocusNode _minFocus = FocusNode();
  final FocusNode _maxFocus = FocusNode();
  bool _isCommittingEdit = false;
  bool _isClosingEditor = false;
  bool _initialMergeSynced = false;
  late final AnimationController _editAnimController;
  late final Listenable _paintListenable;

  // TextPainter 레이아웃 캐시
  String _cachedTextA = '';
  String _cachedTextB = '';
  String _cachedTextMerged = '';
  double _cachedWidthA = 0.0;
  double _cachedWidthB = 0.0;
  double _cachedWidthMerged = 0.0;
  double _cachedHeightA = 0.0;
  double _cachedHeightB = 0.0;
  double _cachedHeightMerged = 0.0;
  TextPainter? _tpA;
  TextPainter? _tpB;
  TextPainter? _tpMerged;
  Color? _cachedTipTextColor;

  double get _span => math.max(1e-6, widget.max - widget.min);

  double get _safeStep => widget.step > 0 ? widget.step : 1.0;

  double _clampVal(double v, double lo, double hi) {
    if (hi < lo) return lo;
    return v.clamp(lo, hi);
  }

  double _snap(double raw) {
    if (raw <= widget.min + _safeStep * 0.25) return widget.min;
    if (raw >= widget.max - _safeStep * 0.25) return widget.max;
    final snapped =
        ((raw - widget.min) / _safeStep).round() * _safeStep + widget.min;
    return _clampVal(snapped, widget.min, widget.max);
  }

  double _effectiveMinGap() => math.max(0.0, math.min(widget.minGap, _span));

  String _formatVal(double raw, bool isMax) {
    final clamped = _clampVal(raw, widget.min, widget.max);
    final display = _safeStep >= 1.0 ? clamped.roundToDouble() : clamped;
    if (widget.valueFormatter != null) {
      return widget.valueFormatter!(display, isMax);
    }
    if (_safeStep >= 1.0) {
      return display.round().toString();
    }
    return display.toStringAsFixed(1);
  }

  String _formatMerged(String a, String b) {
    if (widget.mergedFormatter != null) {
      return widget.mergedFormatter!(a, b);
    }
    return '$a – $b';
  }

  @override
  void initState() {
    super.initState();
    final initA = _clampVal(widget.values.start, widget.min, widget.max);
    final initB = _clampVal(widget.values.end, initA, widget.max);

    _va = _SpringState(value: initA, stiffness: 260, damping: 24);
    _vb = _SpringState(value: initB, stiffness: 260, damping: 24);
    _mergeSpring = _SpringState(value: 0, stiffness: 300, damping: 26);
    _scaleA = _SpringState(value: 1.0, stiffness: 380, damping: 26);
    _scaleB = _SpringState(value: 1.0, stiffness: 380, damping: 26);

    _ticker = createTicker(_onTick);
    _editAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      reverseDuration: const Duration(milliseconds: 150),
    )..addStatusListener((status) {
        if (status == AnimationStatus.dismissed && _isClosingEditor && mounted) {
          setState(() {
            _editingMode = null;
            _isClosingEditor = false;
          });
        }
      });
    _paintListenable = Listenable.merge([_repaintNotifier, _editAnimController]);
    _minEditCtrl = TextEditingController();
    _maxEditCtrl = TextEditingController();
    _minFocus.addListener(_onEditFocusChanged);
    _maxFocus.addListener(_onEditFocusChanged);
  }

  void _onEditFocusChanged() {
    if (_editingMode == null || _isCommittingEdit || _isClosingEditor) return;
    Future.microtask(() {
      if (!mounted ||
          _editingMode == null ||
          _isCommittingEdit ||
          _isClosingEditor) {
        return;
      }
      if (!_minFocus.hasFocus && !_maxFocus.hasFocus) {
        _commitAndCloseEditor();
      }
    });
  }

  void _openEditor(_EditMode mode, {bool focusMax = false}) {
    if (!widget.editable || !widget.enabled) return;
    HapticFeedback.lightImpact();

    final minText = _va.target.round().toString();
    final maxText = _vb.target.round().toString();
    _minEditCtrl.value = TextEditingValue(
      text: minText,
      selection: TextSelection(baseOffset: 0, extentOffset: minText.length),
    );
    _maxEditCtrl.value = TextEditingValue(
      text: maxText,
      selection: TextSelection(baseOffset: 0, extentOffset: maxText.length),
    );

    setState(() {
      _isClosingEditor = false;
      _editingMode = mode;
    });

    if (_reduceMotion()) {
      _editAnimController.value = 1.0;
    } else {
      _editAnimController.forward(from: 0.0);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _editingMode != mode || _isClosingEditor) return;
      if (mode == _EditMode.min || (mode == _EditMode.both && !focusMax)) {
        _minFocus.requestFocus();
      } else {
        _maxFocus.requestFocus();
      }
    });
  }

  void _commitAndCloseEditor() {
    final mode = _editingMode;
    if (mode == null || _isCommittingEdit || _isClosingEditor) return;
    _isCommittingEdit = true;

    final gap = _effectiveMinGap();
    final maxLimit = math.max(widget.min, widget.maxInputLimit ?? widget.max);
    double nextA = _va.target;
    double nextB = _vb.target;
    var changed = false;

    if (mode == _EditMode.min || mode == _EditMode.both) {
      final parsed = int.tryParse(_minEditCtrl.text.trim());
      if (parsed != null) {
        nextA = _clampVal(parsed.toDouble(), widget.min, maxLimit);
      }
    }
    if (mode == _EditMode.max || mode == _EditMode.both) {
      final parsed = int.tryParse(_maxEditCtrl.text.trim());
      if (parsed != null) {
        nextB = _clampVal(parsed.toDouble(), widget.min, maxLimit);
      }
    }

    if (mode == _EditMode.min && nextA > nextB - gap) {
      nextA = _clampVal(nextB - gap, widget.min, nextB);
    } else if (mode == _EditMode.max && nextB < nextA + gap) {
      nextA = _clampVal(nextB - gap, widget.min, nextB);
    } else if (mode == _EditMode.both && nextA > nextB - gap) {
      nextA = _clampVal(nextB - gap, widget.min, nextB);
    }

    if ((nextA - _va.target).abs() > 1e-4 || (nextB - _vb.target).abs() > 1e-4) {
      _va.target = nextA;
      _vb.target = nextB;
      changed = true;
    }

    _minFocus.unfocus();
    _maxFocus.unfocus();

    if (_reduceMotion() || !mounted) {
      _editAnimController.value = 0.0;
      _isClosingEditor = false;
      if (mounted) {
        setState(() => _editingMode = null);
      } else {
        _editingMode = null;
      }
    } else {
      setState(() => _isClosingEditor = true);
      _editAnimController.reverse();
    }
    _isCommittingEdit = false;

    if (changed) {
      final range = RangeValues(_va.target, _vb.target);
      widget.onChanged?.call(range);
      widget.onChangeEnd?.call(range);
    }
    _wakeLoop();
  }

  Rect _tooltipHitRect({
    required double centerX,
    required double width,
    required double height,
    required double trackWidth,
  }) {
    final halfW = width * 0.5;
    final clampedCenter =
        centerX.clamp(halfW, math.max(halfW, trackWidth - halfW));
    final left = _horizontalInset + clampedCenter - halfW;
    final top = _tooltipBottomY - height;
    return Rect.fromLTWH(left, top, width, height).inflate(10.0);
  }

  @override
  void didUpdateWidget(covariant SpringRangeSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isDragging) return;

    final nextA = _clampVal(widget.values.start, widget.min, widget.max);
    final nextB = _clampVal(widget.values.end, nextA, widget.max);
    final rangeChanged =
        oldWidget.min != widget.min || oldWidget.max != widget.max;
    final valChanged =
        (nextA - _va.target).abs() > 1e-4 || (nextB - _vb.target).abs() > 1e-4;

    if (rangeChanged && !valChanged) {
      _va.snapTo(nextA);
      _vb.snapTo(nextB);
      _updateMergeTarget();
      _mergeSpring.snapTo(_mergeSpring.target);
      _repaintNotifier.value++;
      return;
    }

    if (valChanged || rangeChanged) {
      _va.target = nextA;
      _vb.target = nextB;
      if (_reduceMotion()) {
        _va.snapTo(nextA);
        _vb.snapTo(nextB);
        _updateMergeTarget();
        _mergeSpring.snapTo(_mergeSpring.target);
        _repaintNotifier.value++;
      } else {
        _wakeLoop();
      }
    }
  }

  bool _reduceMotion() {
    if (!mounted) return true;
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  void _ensureTextPainters(Color textColor) {
    final textA = _formatVal(_va.x, false);
    final textB = _formatVal(_vb.x, true);
    final mergedText = _formatMerged(textA, textB);
    final styleChanged = _cachedTipTextColor != textColor;

    final baseStyle = AppTypography.caption.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      color: textColor,
      height: 1.15,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    if (styleChanged || textA != _cachedTextA || _tpA == null) {
      _cachedTextA = textA;
      _tpA = TextPainter(
        text: TextSpan(text: textA, style: baseStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      _cachedWidthA = _tpA!.width + _tooltipPadH * 2;
      _cachedHeightA = _tpA!.height + _tooltipPadV * 2;
    }

    if (styleChanged || textB != _cachedTextB || _tpB == null) {
      _cachedTextB = textB;
      _tpB = TextPainter(
        text: TextSpan(text: textB, style: baseStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      _cachedWidthB = _tpB!.width + _tooltipPadH * 2;
      _cachedHeightB = _tpB!.height + _tooltipPadV * 2;
    }

    if (styleChanged || mergedText != _cachedTextMerged || _tpMerged == null) {
      _cachedTextMerged = mergedText;
      _tpMerged = TextPainter(
        text: TextSpan(text: mergedText, style: baseStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      _cachedWidthMerged = _tpMerged!.width + _tooltipPadH * 2;
      _cachedHeightMerged = _tpMerged!.height + _tooltipPadV * 2;
    }

    _cachedTipTextColor = textColor;
  }

  void _updateMergeTarget() {
    final w = math.max(1.0, _lastTrackWidth);
    final xa = ((_va.x - widget.min) / _span) * w;
    final xb = ((_vb.x - widget.min) / _span) * w;
    final need = (_cachedWidthA + _cachedWidthB) * 0.5 + _mergeGap;
    _mergeSpring.target = (xb - xa) < need ? 1.0 : 0.0;
  }

  void _onTick(Duration elapsed) {
    final double rawDt = _lastElapsed == Duration.zero
        ? (1.0 / 60.0)
        : (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    final dt = math.min(math.max(rawDt, 0.001), 1.0 / 30.0);

    _updateMergeTarget();

    const subSteps = 4;
    final subDt = dt / subSteps;
    for (var i = 0; i < subSteps; i++) {
      _va.step(subDt);
      _vb.step(subDt);
      _mergeSpring.step(subDt);
      _scaleA.step(subDt);
      _scaleB.step(subDt);
    }

    _updateMergeTarget();
    _repaintNotifier.value++;

    final valueEps = math.max(0.01, _span * 0.0005);
    final velEps = math.max(0.05, _span * 0.002);
    final settled = !_isDragging &&
        _va.isSettled(posEps: valueEps, velEps: velEps) &&
        _vb.isSettled(posEps: valueEps, velEps: velEps) &&
        _mergeSpring.isSettled(posEps: 0.004, velEps: 0.02) &&
        _scaleA.isSettled(posEps: 0.004, velEps: 0.02) &&
        _scaleB.isSettled(posEps: 0.004, velEps: 0.02);

    if (settled) {
      _va.snapTo(_va.target);
      _vb.snapTo(_vb.target);
      _mergeSpring.snapTo(_mergeSpring.target);
      _scaleA.snapTo(_scaleA.target);
      _scaleB.snapTo(_scaleB.target);
      _ticker.stop();
      _lastElapsed = Duration.zero;
      _repaintNotifier.value++;
    }
  }

  void _wakeLoop() {
    if (_reduceMotion()) {
      _va.snapTo(_va.target);
      _vb.snapTo(_vb.target);
      _scaleA.snapTo(_scaleA.target);
      _scaleB.snapTo(_scaleB.target);
      _updateMergeTarget();
      _mergeSpring.snapTo(_mergeSpring.target);
      _repaintNotifier.value++;
      return;
    }
    if (!_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    }
  }

  double _valueFromLocalX(double localX, double trackWidth) {
    final ratio = ((localX - _horizontalInset) / math.max(1.0, trackWidth))
        .clamp(0.0, 1.0);
    return _snap(widget.min + ratio * _span);
  }

  void _applyTargetForThumb({
    required bool isA,
    required double rawValue,
    required bool emitHaptic,
  }) {
    final gap = _effectiveMinGap();
    if (isA) {
      final next = _snap(_clampVal(rawValue, widget.min, _vb.target - gap));
      if ((next - _va.target).abs() > 1e-4) {
        _va.target = next;
        if (emitHaptic) HapticFeedback.selectionClick();
        widget.onChanged?.call(RangeValues(_va.target, _vb.target));
      }
    } else {
      final next = _snap(_clampVal(rawValue, _va.target + gap, widget.max));
      if ((next - _vb.target).abs() > 1e-4) {
        _vb.target = next;
        if (emitHaptic) HapticFeedback.selectionClick();
        widget.onChanged?.call(RangeValues(_va.target, _vb.target));
      }
    }
    _wakeLoop();
  }

  void _handleTapUp(TapUpDetails details, double trackWidth) {
    if (!widget.enabled) return;
    final pos = details.localPosition;

    if (widget.editable && _cachedWidthA > 0 && _cachedWidthB > 0) {
      final xa = ((_va.x - widget.min) / _span) * trackWidth;
      final xb = ((_vb.x - widget.min) / _span) * trackWidth;
      final fillLeft = xa.clamp(0.0, trackWidth);
      final fillRight = xb.clamp(fillLeft, trackWidth);

      if (_mergeSpring.x >= 0.5) {
        final mid = (fillLeft + fillRight) * 0.5;
        final mergedRect = _tooltipHitRect(
          centerX: mid,
          width: _cachedWidthMerged,
          height: _cachedHeightMerged,
          trackWidth: trackWidth,
        );
        if (mergedRect.contains(pos)) {
          final focusMax = pos.dx >= mergedRect.center.dx;
          _openEditor(_EditMode.both, focusMax: focusMax);
          return;
        }
      } else {
        final rectA = _tooltipHitRect(
          centerX: fillLeft,
          width: _cachedWidthA,
          height: _cachedHeightA,
          trackWidth: trackWidth,
        );
        final rectB = _tooltipHitRect(
          centerX: fillRight,
          width: _cachedWidthB,
          height: _cachedHeightB,
          trackWidth: trackWidth,
        );
        final hitA = rectA.contains(pos);
        final hitB = rectB.contains(pos);
        if (hitA || hitB) {
          if (hitA && hitB) {
            final dA = (pos.dx - rectA.center.dx).abs();
            final dB = (pos.dx - rectB.center.dx).abs();
            _openEditor(dA <= dB ? _EditMode.min : _EditMode.max);
          } else {
            _openEditor(hitA ? _EditMode.min : _EditMode.max);
          }
          return;
        }
      }
    }

    if (_editingMode != null) {
      _commitAndCloseEditor();
      return;
    }

    final clicked = _valueFromLocalX(pos.dx, trackWidth);
    final distA = (clicked - _va.target).abs();
    final distB = (clicked - _vb.target).abs();
    final chooseA = distA == distB ? clicked < _va.target : distA < distB;

    HapticFeedback.lightImpact();
    _applyTargetForThumb(isA: chooseA, rawValue: clicked, emitHaptic: false);
    widget.onChangeEnd?.call(RangeValues(_va.target, _vb.target));
  }

  void _handleDragStart(DragStartDetails details, double trackWidth) {
    if (!widget.enabled) return;
    if (_editingMode != null) {
      _commitAndCloseEditor();
    }
    _isDragging = true;
    final localX = details.localPosition.dx;
    final val = _valueFromLocalX(localX, trackWidth);

    if ((_va.target - _vb.target).abs() < 1e-4) {
      // 두 썸이 같은 위치면 첫 이동 방향으로 조작할 썸을 결정
      _dragPending = true;
      _dragAnchorX = localX;
    } else {
      _dragPending = false;
      final distA = (val - _va.target).abs();
      final distB = (val - _vb.target).abs();
      _dragIsA = distA <= distB;
      if (_dragIsA) {
        _scaleA.target = _thumbPressedScale;
      } else {
        _scaleB.target = _thumbPressedScale;
      }
      _applyTargetForThumb(isA: _dragIsA, rawValue: val, emitHaptic: true);
    }
    _wakeLoop();
  }

  void _handleDragUpdate(DragUpdateDetails details, double trackWidth) {
    if (!widget.enabled || !_isDragging) return;
    final localX = details.localPosition.dx;

    if (_dragPending) {
      final delta = localX - _dragAnchorX;
      if (delta.abs() < 1.5) return;
      _dragPending = false;
      // 오른쪽으로 끌면 최대 썸, 왼쪽으로 끌면 최소 썸
      _dragIsA = delta < 0;
      if (_dragIsA) {
        _scaleA.target = _thumbPressedScale;
      } else {
        _scaleB.target = _thumbPressedScale;
      }
    }

    final val = _valueFromLocalX(localX, trackWidth);
    _applyTargetForThumb(isA: _dragIsA, rawValue: val, emitHaptic: true);
  }

  void _handleDragEnd() {
    if (!_isDragging) return;
    final hadActiveDrag = !_dragPending;
    _isDragging = false;
    _dragPending = false;
    _scaleA.target = 1.0;
    _scaleB.target = 1.0;
    if (hadActiveDrag) {
      widget.onChangeEnd?.call(RangeValues(_va.target, _vb.target));
    }
    _wakeLoop();
  }

  @override
  void dispose() {
    _minFocus.removeListener(_onEditFocusChanged);
    _maxFocus.removeListener(_onEditFocusChanged);
    _minEditCtrl.dispose();
    _maxEditCtrl.dispose();
    _minFocus.dispose();
    _maxFocus.dispose();
    _editAnimController.dispose();
    _ticker.dispose();
    _repaintNotifier.dispose();
    super.dispose();
  }

  Widget _buildInlineInput({
    required Key? inputKey,
    required TextEditingController controller,
    required FocusNode focusNode,
    required double maxLimit,
    required Color textColor,
    required double width,
  }) {
    final safeMax = math.max(0.0, maxLimit);
    return SizedBox(
      width: width,
      child: TextField(
        key: inputKey,
        controller: controller,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        textAlign: TextAlign.center,
        scrollPadding: const EdgeInsets.only(top: 32, bottom: 32),
        inputFormatters: [
          BoundedDecimalTextInputFormatter(
            maxValue: safeMax,
            maxDecimalPlaces: 0,
          ),
        ],
        style: AppTypography.caption.copyWith(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: textColor,
          height: 1.1,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        cursorColor: textColor,
        cursorWidth: 1.5,
        cursorHeight: 14,
        decoration: const InputDecoration(
          isDense: true,
          isCollapsed: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 4),
        ),
        onSubmitted: (_) => _commitAndCloseEditor(),
      ),
    );
  }

  Widget _buildEditorOverlay({
    required double width,
    required double trackWidth,
    required Color tooltipBg,
    required Color tooltipFg,
  }) {
    final mode = _editingMode!;
    final gap = _effectiveMinGap();
    final maxLimit = math.max(widget.min, widget.maxInputLimit ?? widget.max);
    final minUpperLimit = math.max(widget.min, (_vb.target - gap).floorToDouble());
    final digits = math.max(3, maxLimit.round().toString().length);
    final inputW = (digits * 8.5 + 10.0).clamp(38.0, 72.0);
    final unitW = widget.unit.isEmpty ? 0.0 : widget.unit.length * 7.5 + 3.0;
    final pillWidth = mode == _EditMode.both
        ? (inputW * 2 + 18.0 + 24.0).clamp(100.0, width)
        : (inputW + unitW + 22.0).clamp(62.0, width);

    final xa = ((_va.target - widget.min) / _span) * trackWidth;
    final xb = ((_vb.target - widget.min) / _span) * trackWidth;
    final centerX = switch (mode) {
      _EditMode.min => xa,
      _EditMode.max => xb,
      _EditMode.both => (xa + xb) * 0.5,
    };
    final halfW = pillWidth * 0.5;
    final clampedCenter =
        centerX.clamp(halfW, math.max(halfW, trackWidth - halfW));
    final left = (_horizontalInset + clampedCenter - halfW)
        .clamp(0.0, math.max(0.0, width - pillWidth))
        .toDouble();
    final top = _tooltipBottomY - _editPillHeight + 2.0;

    return Positioned(
      left: left,
      top: top,
      child: IgnorePointer(
        ignoring: _isClosingEditor,
        child: TapRegion(
          onTapOutside: (_) => _commitAndCloseEditor(),
          child: AnimatedBuilder(
            animation: _editAnimController,
            builder: (context, child) {
              final isForward =
                  _editAnimController.status == AnimationStatus.forward ||
                      _editAnimController.status == AnimationStatus.completed;
              final raw = _editAnimController.value;
              final curvedScale = isForward
                  ? Curves.easeOutBack.transform(raw)
                  : Curves.easeInCubic.transform(raw);
              final scale = 0.82 + 0.18 * curvedScale;
              final opacity = (isForward
                      ? Curves.easeOut.transform(raw)
                      : Curves.easeIn.transform(raw))
                  .clamp(0.0, 1.0);
              return Opacity(
                opacity: opacity,
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.bottomCenter,
                  child: child,
                ),
              );
            },
            child: Container(
              width: pillWidth,
              height: _editPillHeight,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: tooltipBg,
                borderRadius: BorderRadius.circular(_editPillRadius),
                border: Border.all(
                  color: AppColors.borderStrong,
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (mode == _EditMode.min) ...[
                  _buildInlineInput(
                    inputKey: widget.minInputKey,
                    controller: _minEditCtrl,
                    focusNode: _minFocus,
                    maxLimit: minUpperLimit,
                    textColor: tooltipFg,
                    width: inputW,
                  ),
                  if (widget.unit.isNotEmpty)
                    Text(
                      widget.unit,
                      style: AppTypography.caption.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: tooltipFg.withValues(alpha: 0.7),
                      ),
                    ),
                ] else if (mode == _EditMode.max) ...[
                  _buildInlineInput(
                    inputKey: widget.maxInputKey,
                    controller: _maxEditCtrl,
                    focusNode: _maxFocus,
                    maxLimit: maxLimit,
                    textColor: tooltipFg,
                    width: inputW,
                  ),
                  if (widget.unit.isNotEmpty)
                    Text(
                      widget.unit,
                      style: AppTypography.caption.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: tooltipFg.withValues(alpha: 0.7),
                      ),
                    ),
                ] else ...[
                  _buildInlineInput(
                    inputKey: widget.minInputKey,
                    controller: _minEditCtrl,
                    focusNode: _minFocus,
                    maxLimit: maxLimit,
                    textColor: tooltipFg,
                    width: inputW,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      '–',
                      style: AppTypography.caption.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: tooltipFg.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                  _buildInlineInput(
                    inputKey: widget.maxInputKey,
                    controller: _maxEditCtrl,
                    focusNode: _maxFocus,
                    maxLimit: maxLimit,
                    textColor: tooltipFg,
                    width: inputW,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = widget.activeColor ?? AppColors.primary;
    final trackColor = widget.trackColor ?? AppColors.surfaceElevated;
    final thumbColor = widget.thumbColor ?? activeColor;
    final tooltipBg = widget.tooltipBackgroundColor ?? AppColors.surfaceSubtle;
    final tooltipFg = widget.tooltipTextColor ?? AppColors.textPrimary;

    return Semantics(
      slider: true,
      enabled: widget.enabled,
      value: '${_formatVal(_va.target, false)} ~ ${_formatVal(_vb.target, true)}',
      child: Opacity(
        opacity: widget.enabled ? 1.0 : 0.45,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 280.0;
            final trackWidth = math.max(1.0, width - _horizontalInset * 2);
            _lastTrackWidth = trackWidth;
            if (!_initialMergeSynced) {
              _initialMergeSynced = true;
              _ensureTextPainters(tooltipFg);
              _updateMergeTarget();
              _mergeSpring.snapTo(_mergeSpring.target);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _handleTapUp(d, trackWidth),
              onHorizontalDragStart: (d) => _handleDragStart(d, trackWidth),
              onHorizontalDragUpdate: (d) => _handleDragUpdate(d, trackWidth),
              onHorizontalDragEnd: (_) => _handleDragEnd(),
              onHorizontalDragCancel: _handleDragEnd,
              child: SizedBox(
                width: width,
                height: _totalHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedBuilder(
                      animation: _paintListenable,
                      builder: (context, _) {
                        _ensureTextPainters(tooltipFg);
                        final m = _mergeSpring.x.clamp(0.0, 1.0);
                        return CustomPaint(
                          size: Size(width, _totalHeight),
                          painter: _SpringRangeSliderPainter(
                            min: widget.min,
                            span: _span,
                            trackInset: _horizontalInset,
                            trackCenterY: _trackCenterY,
                            tooltipBottomY: _tooltipBottomY,
                            tooltipPadH: _tooltipPadH,
                            tooltipPadV: _tooltipPadV,
                            tooltipRadius: _tooltipRadius,
                            thumbBaseRadius: _thumbBaseRadius,
                            valA: _va.x,
                            valB: _vb.x,
                            velA: _va.v,
                            velB: _vb.v,
                            scaleA: _scaleA.x,
                            scaleB: _scaleB.x,
                            mergeProgress: m,
                            editingMode: _editingMode,
                            editProgress: _editAnimController.value,
                            activeColor: activeColor,
                            trackColor: trackColor,
                            thumbColor: thumbColor,
                            tooltipBg: tooltipBg,
                            tpA: _tpA!,
                            tpB: _tpB!,
                            tpMerged: _tpMerged!,
                            tipWidthA: _cachedWidthA,
                            tipWidthB: _cachedWidthB,
                            tipWidthMerged: _cachedWidthMerged,
                            tipHeightA: _cachedHeightA,
                            tipHeightB: _cachedHeightB,
                            tipHeightMerged: _cachedHeightMerged,
                          ),
                        );
                      },
                    ),
                    if (_editingMode != null)
                      _buildEditorOverlay(
                        width: width,
                        trackWidth: trackWidth,
                        tooltipBg: tooltipBg,
                        tooltipFg: tooltipFg,
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SpringRangeSliderPainter extends CustomPainter {
  const _SpringRangeSliderPainter({
    required this.min,
    required this.span,
    required this.trackInset,
    required this.trackCenterY,
    required this.tooltipBottomY,
    required this.tooltipPadH,
    required this.tooltipPadV,
    required this.tooltipRadius,
    required this.thumbBaseRadius,
    required this.valA,
    required this.valB,
    required this.velA,
    required this.velB,
    required this.scaleA,
    required this.scaleB,
    required this.mergeProgress,
    required this.editingMode,
    required this.editProgress,
    required this.activeColor,
    required this.trackColor,
    required this.thumbColor,
    required this.tooltipBg,
    required this.tpA,
    required this.tpB,
    required this.tpMerged,
    required this.tipWidthA,
    required this.tipWidthB,
    required this.tipWidthMerged,
    required this.tipHeightA,
    required this.tipHeightB,
    required this.tipHeightMerged,
  });

  final double min;
  final double span;
  final double trackInset;
  final double trackCenterY;
  final double tooltipBottomY;
  final double tooltipPadH;
  final double tooltipPadV;
  final double tooltipRadius;
  final double thumbBaseRadius;
  final double valA;
  final double valB;
  final double velA;
  final double velB;
  final double scaleA;
  final double scaleB;
  final double mergeProgress;
  final _EditMode? editingMode;
  final double editProgress;
  final Color activeColor;
  final Color trackColor;
  final Color thumbColor;
  final Color tooltipBg;
  final TextPainter tpA;
  final TextPainter tpB;
  final TextPainter tpMerged;
  final double tipWidthA;
  final double tipWidthB;
  final double tipWidthMerged;
  final double tipHeightA;
  final double tipHeightB;
  final double tipHeightMerged;

  void _drawTooltip({
    required Canvas canvas,
    required TextPainter tp,
    required double tipWidth,
    required double tipHeight,
    required double trackWidth,
    required double centerX,
    required double vel,
    required double opacity,
    required double scale,
  }) {
    if (opacity <= 0.01) return;

    final tiltDeg = ((vel / span) * trackWidth * -0.02).clamp(-12.0, 12.0);
    final tiltRad = tiltDeg * math.pi / 180.0;
    final halfW = tipWidth * 0.5;
    final clampedCenter =
        centerX.clamp(halfW, math.max(halfW, trackWidth - halfW));
    final pivotX = trackInset + clampedCenter;
    final pivotY = tooltipBottomY;

    canvas.save();
    canvas.translate(pivotX, pivotY);
    canvas.rotate(tiltRad);
    canvas.scale(scale, scale);

    final rect = Rect.fromLTWH(-halfW, -tipHeight, tipWidth, tipHeight);
    final rrect =
        RRect.fromRectAndRadius(rect, Radius.circular(tooltipRadius));
    final bgPaint = Paint()
      ..color = tooltipBg.withValues(alpha: (tooltipBg.a * opacity).clamp(0.0, 1.0));
    canvas.drawRRect(rrect, bgPaint);

    final borderPaint = Paint()
      ..color = AppColors.borderStrong
          .withValues(alpha: (AppColors.borderStrong.a * opacity).clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(rrect, borderPaint);

    if (opacity >= 0.98) {
      tp.paint(canvas, Offset(-halfW + tooltipPadH, -tipHeight + tooltipPadV));
    } else {
      canvas.saveLayer(
        rect,
        Paint()..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0)),
      );
      tp.paint(canvas, Offset(-halfW + tooltipPadH, -tipHeight + tooltipPadV));
      canvas.restore();
    }

    canvas.restore();
  }

  static const double _barHalfHeight = 2.5;
  static const double _filletRadius = 15.0;

  Path _buildLiquidRangePath({
    required double xA,
    required double xB,
    required double cy,
    required double rA,
    required double rB,
  }) {
    final safeRA = math.max(_barHalfHeight + 0.5, rA);
    final safeRB = math.max(_barHalfHeight + 0.5, rB);
    final d = xB - xA;

    // Case 0: 두 원이 거의 겹쳐 하나가 다른 하나를 포함하는 경우
    if (d <= (safeRA - safeRB).abs() + 0.5) {
      final center = safeRA >= safeRB ? Offset(xA, cy) : Offset(xB, cy);
      return Path()
        ..addOval(Rect.fromCircle(center: center, radius: math.max(safeRA, safeRB)));
    }

    final dxA = math.sqrt(
      math.max(0.0, (safeRA - _barHalfHeight) * (safeRA + _barHalfHeight + 2 * _filletRadius)),
    );
    final dxB = math.sqrt(
      math.max(0.0, (safeRB - _barHalfHeight) * (safeRB + _barHalfHeight + 2 * _filletRadius)),
    );

    // Case 1: 두 썸이 떨어져 직선 바 구간과 부드러운 필렛 곡선이 함께 있는 경우
    if (d >= dxA + dxB) {
      final ratioA = safeRA / (safeRA + _filletRadius);
      final ratioB = safeRB / (safeRB + _filletRadius);
      final tAx = xA + dxA * ratioA;
      final tAyOff = (_barHalfHeight + _filletRadius) * ratioA;
      final tBx = xB - dxB * ratioB;
      final tByOff = (_barHalfHeight + _filletRadius) * ratioB;

      return Path()
        ..moveTo(tAx, cy + tAyOff)
        ..arcToPoint(
          Offset(tAx, cy - tAyOff),
          radius: Radius.circular(safeRA),
          largeArc: true,
          clockwise: true,
        )
        ..arcToPoint(
          Offset(xA + dxA, cy - _barHalfHeight),
          radius: const Radius.circular(_filletRadius),
          largeArc: false,
          clockwise: false,
        )
        ..lineTo(xB - dxB, cy - _barHalfHeight)
        ..arcToPoint(
          Offset(tBx, cy - tByOff),
          radius: const Radius.circular(_filletRadius),
          largeArc: false,
          clockwise: false,
        )
        ..arcToPoint(
          Offset(tBx, cy + tByOff),
          radius: Radius.circular(safeRB),
          largeArc: true,
          clockwise: true,
        )
        ..arcToPoint(
          Offset(xB - dxB, cy + _barHalfHeight),
          radius: const Radius.circular(_filletRadius),
          largeArc: false,
          clockwise: false,
        )
        ..lineTo(xA + dxA, cy + _barHalfHeight)
        ..arcToPoint(
          Offset(tAx, cy + tAyOff),
          radius: const Radius.circular(_filletRadius),
          largeArc: false,
          clockwise: false,
        )
        ..close();
    }

    // Case 2: 두 썸이 가까워 리퀴드 메타볼 브릿지로 이어지는 경우
    final r1 = safeRA + _filletRadius;
    final r2 = safeRB + _filletRadius;
    final a = (r1 * r1 - r2 * r2 + d * d) / (2 * d);
    final bSq = r1 * r1 - a * a;
    if (bSq <= 0) {
      return Path()
        ..addOval(Rect.fromCircle(center: Offset(xA, cy), radius: safeRA))
        ..addOval(Rect.fromCircle(center: Offset(xB, cy), radius: safeRB));
    }

    final b = math.sqrt(bSq);
    final tAx = xA + a * (safeRA / r1);
    final tAyOff = b * (safeRA / r1);
    final tBx = xB - (d - a) * (safeRB / r2);
    final tByOff = b * (safeRB / r2);

    return Path()
      ..moveTo(tAx, cy + tAyOff)
      ..arcToPoint(
        Offset(tAx, cy - tAyOff),
        radius: Radius.circular(safeRA),
        largeArc: a >= 0,
        clockwise: true,
      )
      ..arcToPoint(
        Offset(tBx, cy - tByOff),
        radius: const Radius.circular(_filletRadius),
        largeArc: false,
        clockwise: false,
      )
      ..arcToPoint(
        Offset(tBx, cy + tByOff),
        radius: Radius.circular(safeRB),
        largeArc: (d - a) >= 0,
        clockwise: true,
      )
      ..arcToPoint(
        Offset(tAx, cy + tAyOff),
        radius: const Radius.circular(_filletRadius),
        largeArc: false,
        clockwise: false,
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final trackWidth = math.max(1.0, size.width - trackInset * 2);
    final xa = ((valA - min) / span) * trackWidth;
    final xb = ((valB - min) / span) * trackWidth;

    // 1. 트랙 배경
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        trackInset,
        trackCenterY - _barHalfHeight,
        trackWidth,
        _barHalfHeight * 2,
      ),
      const Radius.circular(999),
    );
    canvas.drawRRect(trackRect, Paint()..color = trackColor);

    // 2. 활성 바 + 듀얼 썸 통합 리퀴드 필렛 패스 (단일 색상)
    final fillLeft = xa.clamp(0.0, trackWidth);
    final fillRight = xb.clamp(fillLeft, trackWidth);
    final rA = thumbBaseRadius * scaleA;
    final rB = thumbBaseRadius * scaleB;
    final liquidPath = _buildLiquidRangePath(
      xA: trackInset + fillLeft,
      xB: trackInset + fillRight,
      cy: trackCenterY,
      rA: rA,
      rB: rB,
    );
    canvas.drawPath(liquidPath, Paint()..color = thumbColor);

    // 4. 부유 말풍선 3종 (개별 2개 <-> 병합 1개 부드러운 크로스페이드)
    final m = mergeProgress;
    final mid = (fillLeft + fillRight) * 0.5;
    final editFade = (1.0 - editProgress).clamp(0.0, 1.0);
    final fadeA = (editingMode == _EditMode.min || editingMode == _EditMode.both)
        ? editFade
        : 1.0;
    final fadeB = (editingMode == _EditMode.max || editingMode == _EditMode.both)
        ? editFade
        : 1.0;
    final fadeMerged = editingMode == _EditMode.both ? editFade : 1.0;

    _drawTooltip(
      canvas: canvas,
      tp: tpA,
      tipWidth: tipWidthA,
      tipHeight: tipHeightA,
      trackWidth: trackWidth,
      centerX: fillLeft + (mid - fillLeft) * m,
      vel: velA,
      opacity: (1.0 - m) * fadeA,
      scale: 1.0 - 0.2 * m,
    );
    _drawTooltip(
      canvas: canvas,
      tp: tpB,
      tipWidth: tipWidthB,
      tipHeight: tipHeightB,
      trackWidth: trackWidth,
      centerX: fillRight + (mid - fillRight) * m,
      vel: velB,
      opacity: (1.0 - m) * fadeB,
      scale: 1.0 - 0.2 * m,
    );
    _drawTooltip(
      canvas: canvas,
      tp: tpMerged,
      tipWidth: tipWidthMerged,
      tipHeight: tipHeightMerged,
      trackWidth: trackWidth,
      centerX: mid,
      vel: (velA + velB) * 0.5,
      opacity: m * fadeMerged,
      scale: 0.8 + 0.2 * m,
    );
  }

  @override
  bool shouldRepaint(covariant _SpringRangeSliderPainter oldDelegate) {
    return true;
  }
}
