import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_typography.dart';

/// [SpringDropdown]의 각 선택지 데이터 모델
class SpringDropdownOption<T> {
  const SpringDropdownOption({
    required this.value,
    required this.label,
    this.triggerLabel,
    this.subLabel,
    this.soldOut = false,
    this.disabled = false,
    this.dotColor,
    this.itemKey,
  });

  final T value;
  final String label;
  final String? triggerLabel;
  final String? subLabel;
  final bool soldOut;
  final bool disabled;
  final Color? dotColor;
  final Key? itemKey;
}

/// 드롭다운 메뉴 수평 정렬 방식
enum SpringDropdownAlign {
  stretch,
  left,
  right,
}

/// 드롭다운 메뉴 펼침 방향
enum SpringDropdownDirection {
  auto,
  up,
  down,
}

class _SpringState {
  _SpringState(this.x, this.k, this.c) : t = x;

  double x;
  double v = 0;
  double t;
  double k;
  double c;

  void tune(double newK, double newC, {required bool reduceMotion}) {
    k = newK;
    c = reduceMotion ? 2.0 * math.sqrt(newK) : newC;
  }

  void step(double dt) {
    final a = -k * (x - t) - c * v;
    v += a * dt;
    x += v * dt;
  }

  bool isSettled([double eps = 0.004]) {
    return (x - t).abs() <= eps && v.abs() <= eps * 10;
  }
}

class _RowMotion {
  _RowMotion({required bool initiallyOpen})
      : s = _SpringState(initiallyOpen ? 1 : 0, 300, 24),
        k = _SpringState(0, 260, 26);

  final _SpringState s;
  final _SpringState k;
}

/// 공용 스프링 물리 드롭다운
/// (하단 공간 부족 시 자동 상단 펼침 · 트리거 롤업 · 스트레치 하이라이트 · 체크마크 드로잉)
class SpringDropdown<T> extends StatefulWidget {
  const SpringDropdown({
    super.key,
    required this.options,
    required this.value,
    this.onSelect,
    this.placeholder = '선택해 주세요',
    this.disabled = false,
    this.compact = false,
    this.align = SpringDropdownAlign.stretch,
    this.direction = SpringDropdownDirection.auto,
    this.menuWidth,
    this.forceClose = false,
    this.height,
    this.borderRadius,
    this.backgroundColor,
    this.triggerPadding,
    this.triggerTextStyle,
  });

  final List<SpringDropdownOption<T>> options;
  final T? value;
  final ValueChanged<T>? onSelect;
  final String placeholder;
  final bool disabled;
  final bool compact;
  final SpringDropdownAlign align;
  final SpringDropdownDirection direction;
  final double? menuWidth;
  final bool forceClose;
  final double? height;
  final BorderRadius? borderRadius;
  final Color? backgroundColor;
  final EdgeInsetsGeometry? triggerPadding;
  final TextStyle? triggerTextStyle;

  @override
  State<SpringDropdown<T>> createState() => _SpringDropdownState<T>();
}

class _SpringDropdownState<T> extends State<SpringDropdown<T>>
    with SingleTickerProviderStateMixin {
  static const double _rowH = 44.0;
  static const double _pad = 6.0;
  static const double _menuGap = 8.0;
  static const double _viewportMargin = 12.0;

  final OverlayPortalController _overlayController = OverlayPortalController();
  final GlobalKey _triggerKey = GlobalKey();
  final _SpringFrameNotifier _frameNotifier = _SpringFrameNotifier();
  late final Ticker _ticker;

  Duration? _lastElapsed;
  final Set<Timer> _pendingTimers = <Timer>{};

  bool _open = false;
  bool _openUpward = false;
  int _hoveredIdx = -1;
  int _frontSlot = 0;
  final List<SpringDropdownOption<T>?> _slotData =
      List<SpringDropdownOption<T>?>.filled(2, null);

  Rect _triggerRect = Rect.zero;
  Size _viewportSize = Size.zero;

  // 코어 스프링들 (AppMotion 물리 프리셋 기반)
  final _SpringState _h = _SpringState(
    0,
    AppMotion.expandSpring.stiffness,
    AppMotion.expandSpring.damping,
  );
  final _SpringState _c = _SpringState(0, 300, 18);
  final _SpringState _o = _SpringState(
    0,
    AppMotion.fadeSpring.stiffness,
    AppMotion.fadeSpring.damping,
  );
  final _SpringState _ts = _SpringState(
    1,
    AppMotion.pressSpring.stiffness,
    AppMotion.pressSpring.damping,
  );
  final _SpringState _r = _SpringState(
    1,
    AppMotion.settleSpring.stiffness,
    AppMotion.settleSpring.damping,
  );
  final _SpringState _ht = _SpringState(_pad, 620, 36);
  final _SpringState _hb = _SpringState(_pad + _rowH, 620, 36);
  final _SpringState _ho = _SpringState(0, 400, 32);

  List<_RowMotion> _rowMotions = <_RowMotion>[];
  T? _lastRenderedValue;
  bool _hasLastRenderedValue = false;
  String _lastOptionsSig = '';

  double get _menuHeight =>
      _pad * 2 + _rowH * math.max(1, widget.options.length);

  int get _selectedIndex =>
      widget.options.indexWhere((o) => o.value == widget.value);

  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _syncOptionsAndValue(initial: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(covariant SpringDropdown<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.forceClose && _open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.forceClose && _open) {
          _setOpen(false);
        }
      });
    }
    _syncOptionsAndValue(initial: false);
  }

  @override
  void dispose() {
    _clearTimers();
    _ticker.dispose();
    _frameNotifier.dispose();
    super.dispose();
  }

  void _schedule(int ms, VoidCallback fn) {
    if (ms <= 0) {
      fn();
      return;
    }
    late final Timer timer;
    timer = Timer(Duration(milliseconds: ms), () {
      _pendingTimers.remove(timer);
      if (mounted) {
        fn();
      }
    });
    _pendingTimers.add(timer);
  }

  void _clearTimers() {
    for (final timer in _pendingTimers) {
      timer.cancel();
    }
    _pendingTimers.clear();
  }

  void _syncRowMotions(int activeIdx) {
    _rowMotions = List<_RowMotion>.generate(widget.options.length, (i) {
      final rm = _RowMotion(initiallyOpen: _open);
      rm.k.x = i == activeIdx ? 1.0 : 0.0;
      rm.k.t = i == activeIdx ? 1.0 : 0.0;
      return rm;
    });
  }

  void _syncOptionsAndValue({required bool initial}) {
    final list = widget.options;
    final selIdx = _selectedIndex;
    final sig = list
        .map((o) => '${o.value}\u0001${o.label}\u0001${o.disabled}\u0001${o.soldOut}')
        .join('\u0000');
    final selectedOpt = selIdx >= 0
        ? list[selIdx]
        : (widget.value == null && widget.placeholder.isNotEmpty
            ? null
            : (list.isNotEmpty ? list.first : null));
    final reduce = _reduceMotion;

    if (sig != _lastOptionsSig) {
      _lastOptionsSig = sig;
      _clearTimers();
      if (_open) {
        _open = false;
        _hoveredIdx = -1;
        _h.x = _h.t = 0;
        _h.v = 0;
        _c.x = _c.t = 0;
        _c.v = 0;
        _o.x = _o.t = 0;
        _o.v = 0;
        _ho.x = _ho.t = 0;
        _ho.v = 0;
        if (_overlayController.isShowing) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_open && _overlayController.isShowing) {
              _overlayController.hide();
            }
          });
        }
      }
      _syncRowMotions(selIdx);

      final prevOpt = _slotData[_frontSlot];
      if (!initial &&
          prevOpt != null &&
          selectedOpt != null &&
          prevOpt.value != selectedOpt.value &&
          !reduce) {
        final nextSlot = _frontSlot ^ 1;
        _slotData[nextSlot] = selectedOpt;
        _frontSlot = nextSlot;
        _r.x = 0;
        _r.v = 0;
        _r.t = 1;
      } else {
        _slotData[0] = selectedOpt;
        _slotData[1] = null;
        _frontSlot = 0;
        _r.x = _r.t = 1;
        _r.v = 0;
      }
      _lastRenderedValue = selectedOpt?.value;
      _hasLastRenderedValue = selectedOpt != null;
      if (!initial) _wakeLoop();
      return;
    }

    var needsWake = false;
    if (selectedOpt != null &&
        (!_hasLastRenderedValue || selectedOpt.value != _lastRenderedValue)) {
      final hadPrev = _hasLastRenderedValue;
      _lastRenderedValue = selectedOpt.value;
      _hasLastRenderedValue = true;
      needsWake = true;
      if (hadPrev && !reduce) {
        final nextSlot = _frontSlot ^ 1;
        _slotData[nextSlot] = selectedOpt;
        _frontSlot = nextSlot;
        _r.x = 0;
        _r.v = 0;
        _r.t = 1;
      } else {
        _slotData[0] = selectedOpt;
        _slotData[1] = null;
        _frontSlot = 0;
        _r.x = _r.t = 1;
        _r.v = 0;
      }
    }

    for (var i = 0; i < _rowMotions.length; i++) {
      final target = i == selIdx ? 1.0 : 0.0;
      if (_rowMotions[i].k.t != target) {
        _rowMotions[i].k.t = target;
        needsWake = true;
      }
    }
    if (!initial && needsWake) _wakeLoop();
  }

  void _measureTriggerAndDirection() {
    final box = _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final topLeft = box.localToGlobal(Offset.zero);
    _triggerRect = topLeft & box.size;
    _viewportSize = MediaQuery.sizeOf(context);

    switch (widget.direction) {
      case SpringDropdownDirection.up:
        _openUpward = true;
      case SpringDropdownDirection.down:
        _openUpward = false;
      case SpringDropdownDirection.auto:
        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
        final needed = _menuHeight + _menuGap + _viewportMargin;
        final spaceBelow =
            _viewportSize.height - bottomInset - _triggerRect.bottom;
        final spaceAbove = _triggerRect.top;
        _openUpward = spaceBelow < needed && spaceAbove > spaceBelow;
    }
  }

  void _hoverRow(int idx, {bool snap = false}) {
    if (idx == _hoveredIdx || idx < 0 || idx >= widget.options.length) return;
    if (widget.options[idx].disabled) return;

    final top = _pad + idx * _rowH;
    final reduce = _reduceMotion;

    if (snap || _hoveredIdx < 0 || reduce) {
      _ht.x = _ht.t = top;
      _hb.x = _hb.t = top + _rowH;
      _ht.v = _hb.v = 0;
    } else {
      final down = idx > _hoveredIdx;
      (down ? _hb : _ht).tune(620, 36, reduceMotion: reduce);
      (down ? _ht : _hb).tune(200, 20, reduceMotion: reduce);
      _ht.t = top;
      _hb.t = top + _rowH;
    }
    _hoveredIdx = idx;
    _ho.t = 1.0;
    _wakeLoop();
  }

  void _setOpen(bool nextOpen) {
    if (widget.disabled && nextOpen) return;
    if (_open == nextOpen) return;
    _clearTimers();

    if (nextOpen) {
      _measureTriggerAndDirection();
      if (!_overlayController.isShowing) {
        _overlayController.show();
      }
    }

    setState(() {
      _open = nextOpen;
    });

    final reduce = _reduceMotion;
    final mh = _menuHeight;

    _h.tune(300, 23, reduceMotion: reduce);
    _c.tune(300, 18, reduceMotion: reduce);
    _o.tune(400, 34, reduceMotion: reduce);
    _h.t = nextOpen ? mh : 0.0;
    _c.t = nextOpen ? 1.0 : 0.0;
    _o.t = nextOpen ? 1.0 : 0.0;

    final n = _rowMotions.length;
    for (var i = 0; i < n; i++) {
      final orderIdx = _openUpward ? n - 1 - i : i;
      final delay = reduce
          ? 0
          : (nextOpen ? 45 + orderIdx * 40 : (n - 1 - orderIdx) * 18);
      _schedule(delay, () {
        if (i < _rowMotions.length) {
          _rowMotions[i].s.tune(300, 24, reduceMotion: _reduceMotion);
          _rowMotions[i].s.t = _open ? 1.0 : 0.0;
          _wakeLoop();
        }
      });
    }

    if (nextOpen) {
      final selIdx = _selectedIndex;
      for (var i = 0; i < n; i++) {
        final isSel = i == selIdx;
        _rowMotions[i].k.x = isSel ? 1.0 : 0.0;
        _rowMotions[i].k.t = isSel ? 1.0 : 0.0;
        _rowMotions[i].k.v = 0.0;
      }
      final firstEnabled = widget.options.indexWhere((o) => !o.disabled);
      final initialIdx =
          selIdx >= 0 && !widget.options[selIdx].disabled ? selIdx : firstEnabled;
      if (initialIdx >= 0) {
        _hoverRow(initialIdx, snap: true);
      }
    } else {
      final selIdx = _selectedIndex;
      for (var i = 0; i < n; i++) {
        _rowMotions[i].k.t = i == selIdx ? 1.0 : 0.0;
      }
      _hoveredIdx = -1;
      _ho.t = 0.0;
    }

    _wakeLoop();
  }

  void _pickOption(int idx) {
    if (idx < 0 || idx >= widget.options.length) return;
    final opt = widget.options[idx];
    if (opt.disabled) return;

    final reduce = _reduceMotion;
    _ts.tune(500, 18, reduceMotion: reduce);
    _ts.x = reduce ? 1.0 : 0.96;
    for (var i = 0; i < _rowMotions.length; i++) {
      _rowMotions[i].k.t = i == idx ? 1.0 : 0.0;
    }
    widget.onSelect?.call(opt.value);
    _wakeLoop();

    _schedule(reduce ? 0 : 210, () {
      _setOpen(false);
    });
  }

  void _handleTriggerTap() {
    if (widget.disabled || widget.options.isEmpty) return;
    final reduce = _reduceMotion;
    _ts.tune(500, 18, reduceMotion: reduce);
    _ts.x = reduce ? 1.0 : 0.968;
    _setOpen(!_open);
  }

  void _wakeLoop() {
    if (!mounted) return;
    if (!_ticker.isActive) {
      _lastElapsed = null;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    final rawDt = prev == null
        ? 1 / 60
        : (elapsed - prev).inMicroseconds / 1000000.0;
    final dt = rawDt.clamp(1 / 240, 1 / 30);

    const sub = 4;
    final subDt = dt / sub;
    for (var step = 0; step < sub; step++) {
      _h.step(subDt);
      _c.step(subDt);
      _o.step(subDt);
      _ts.step(subDt);
      _r.step(subDt);
      _ht.step(subDt);
      _hb.step(subDt);
      _ho.step(subDt);
      for (var i = 0; i < _rowMotions.length; i++) {
        _rowMotions[i].s.step(subDt);
        _rowMotions[i].k.step(subDt);
      }
    }

    var moving = _pendingTimers.isNotEmpty ||
        !_h.isSettled(0.08) ||
        !_c.isSettled() ||
        !_o.isSettled() ||
        !_ts.isSettled() ||
        !_r.isSettled() ||
        !_ht.isSettled(0.08) ||
        !_hb.isSettled(0.08) ||
        !_ho.isSettled();

    if (!moving) {
      for (var i = 0; i < _rowMotions.length; i++) {
        if (!_rowMotions[i].s.isSettled() || !_rowMotions[i].k.isSettled()) {
          moving = true;
          break;
        }
      }
    }

    if (!_open &&
        _h.x < 1.0 &&
        _pendingTimers.isEmpty &&
        _overlayController.isShowing) {
      _overlayController.hide();
    }

    if (!moving && _ticker.isActive) {
      _ticker.stop();
      _lastElapsed = null;
    }

    if (mounted) {
      _frameNotifier.notify();
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveHeight =
        widget.height ?? (widget.compact ? 42.0 : 48.0);
    final effectiveRadius = widget.borderRadius ??
        BorderRadius.circular(widget.compact ? 999.0 : 14.0);
    final effectiveBg = widget.backgroundColor ?? AppColors.surface;
    final effectivePadding = widget.triggerPadding ??
        (widget.compact
            ? const EdgeInsets.fromLTRB(14, 0, 11, 0)
            : const EdgeInsets.fromLTRB(16, 0, 14, 0));

    return OverlayPortal(
      controller: _overlayController,
      overlayChildBuilder: (overlayContext) => ListenableBuilder(
        listenable: _frameNotifier,
        builder: (ctx, _) => _buildOverlay(ctx),
      ),
      child: Opacity(
        opacity: widget.disabled ? 0.55 : 1.0,
        child: ListenableBuilder(
          listenable: _frameNotifier,
          builder: (context, _) {
            return Transform.scale(
              scale: _ts.x,
              child: GestureDetector(
                key: _triggerKey,
                onTap: widget.disabled ? null : _handleTriggerTap,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: effectiveHeight,
                  padding: effectivePadding,
                  decoration: BoxDecoration(
                    color: effectiveBg,
                    borderRadius: effectiveRadius,
                    border: widget.compact
                        ? Border.all(color: AppColors.border, width: 1)
                        : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRect(
                          child: SizedBox(
                            height: effectiveHeight,
                            child: Stack(
                              alignment: Alignment.centerLeft,
                              children: [
                                _buildSlot(0),
                                _buildSlot(1),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: widget.compact ? 5 : 8),
                      Transform.rotate(
                        angle: math.pi * _c.x,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: widget.compact ? 16 : 18,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSlot(int slotIndex) {
    final opt = _slotData[slotIndex];
    final isFront = slotIndex == _frontSlot;
    final r = _r.x;

    final opacity = isFront ? r.clamp(0.0, 1.0) : (1.0 - r).clamp(0.0, 1.0);
    final dy = isFront ? (1.0 - r) * 20.0 : -r * 20.0;

    if (opacity <= 0.001 && !isFront) {
      return const SizedBox.shrink();
    }

    final baseStyle = widget.triggerTextStyle ??
        (widget.compact
            ? AppTypography.label.copyWith(fontSize: 13)
            : AppTypography.label.copyWith(fontSize: 14));

    Widget content;
    if (opt != null) {
      final displayLabel = opt.triggerLabel ?? opt.label;
      content = Row(
        children: [
          if (opt.dotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: opt.dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              displayLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: baseStyle.copyWith(
                color: opt.soldOut
                    ? AppColors.textMuted
                    : (baseStyle.color ?? AppColors.textPrimary),
                decoration:
                    opt.soldOut ? TextDecoration.lineThrough : TextDecoration.none,
              ),
            ),
          ),
          if (opt.subLabel != null) ...[
            const SizedBox(width: 6),
            Text(
              opt.subLabel!,
              style: AppTypography.caption.copyWith(
                color: AppColors.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      );
    } else if (isFront) {
      content = Text(
        widget.placeholder,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: baseStyle.copyWith(
          color: AppColors.textMuted,
          fontWeight: FontWeight.w400,
        ),
      );
    } else {
      return const SizedBox.shrink();
    }

    return Transform.translate(
      offset: Offset(0, dy),
      child: Opacity(
        opacity: opacity,
        child: content,
      ),
    );
  }

  Widget _buildOverlay(BuildContext context) {
    // 키보드 표시/스크롤 등으로 트리거 위치가 변해도 실시간 추종
    final box = _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      _triggerRect = box.localToGlobal(Offset.zero) & box.size;
      _viewportSize = MediaQuery.sizeOf(context);
    }

    final mh = _menuHeight;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final availableSpace = _openUpward
        ? math.max(88.0, _triggerRect.top - topInset - _menuGap - _viewportMargin)
        : math.max(
            88.0,
            _viewportSize.height -
                bottomInset -
                _triggerRect.bottom -
                _menuGap -
                _viewportMargin,
          );
    final maxVisibleH = math.min(mh, availableSpace);
    final h = math.min(math.max(0.0, _h.x), maxVisibleH);
    final o = _o.x.clamp(0.0, 1.0);
    final isMenuVisible = h >= 1.0;

    if (!isMenuVisible && !_open) {
      return const SizedBox.shrink();
    }

    final double resolvedWidth;
    if (widget.align == SpringDropdownAlign.stretch) {
      resolvedWidth = widget.menuWidth != null
          ? math.max(_triggerRect.width, widget.menuWidth!)
          : _triggerRect.width;
    } else {
      resolvedWidth = widget.menuWidth ?? math.max(_triggerRect.width, 140.0);
    }

    double left;
    switch (widget.align) {
      case SpringDropdownAlign.right:
        left = _triggerRect.right - resolvedWidth;
      case SpringDropdownAlign.left:
      case SpringDropdownAlign.stretch:
        left = _triggerRect.left;
    }
    final maxLeft =
        math.max(_viewportMargin, _viewportSize.width - resolvedWidth - _viewportMargin);
    left = left.clamp(_viewportMargin, maxLeft);

    final double? top = _openUpward ? null : _triggerRect.bottom + _menuGap;
    final double? bottom =
        _openUpward ? (_viewportSize.height - _triggerRect.top + _menuGap) : null;

    final scaleX = 0.92 + 0.08 * (h / mh).clamp(0.0, 1.05);
    final rowSlideDir = _openUpward ? 1.0 : -1.0;
    final menuBg = Color.lerp(AppColors.surface, AppColors.background, 0.06)!
        .withValues(alpha: 0.94);

    final htMax = math.max(_pad, mh - _pad - 16.0);
    final ht = _ht.x.clamp(_pad, math.max(_pad, _hb.x - 16.0)).clamp(_pad, htMax).toDouble();
    final hb = _hb.x.clamp(ht + 16.0, math.max(ht + 16.0, mh - _pad)).toDouble();
    final hlOpacity = (_ho.x.clamp(0.0, 1.0) * o).clamp(0.0, 1.0);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => _setOpen(false),
          ),
        ),
        Positioned(
          left: left,
          top: top,
          bottom: bottom,
          width: resolvedWidth,
          child: Opacity(
            opacity: o,
            child: Transform.scale(
              scaleX: scaleX,
              alignment: Alignment(
                widget.align == SpringDropdownAlign.right ? 0.7 : 0.0,
                _openUpward ? 1.0 : -1.0,
              ),
              child: Container(
                height: h,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      offset: Offset(0, _openUpward ? -18 : 18),
                      blurRadius: 40,
                      color: AppColors.scrim.withValues(alpha: 0.52),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Container(
                      color: menuBg,
                      child: SingleChildScrollView(
                        physics: mh > maxVisibleH
                            ? const ClampingScrollPhysics()
                            : const NeverScrollableScrollPhysics(),
                        child: SizedBox(
                          height: mh,
                          child: Stack(
                            children: [
                              Positioned(
                                left: _pad,
                                right: _pad,
                                top: ht,
                                height: hb - ht,
                                child: IgnorePointer(
                                  child: Opacity(
                                    opacity: hlOpacity,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: AppColors.textPrimary
                                            .withValues(alpha: 0.09),
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(_pad),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (var i = 0;
                                        i < widget.options.length;
                                        i++)
                                      _buildOptionRow(
                                        i,
                                        widget.options[i],
                                        rowSlideDir,
                                      ),
                                  ],
                                ),
                              ),
                            ],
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
      ],
    );
  }

  Widget _buildOptionRow(
    int index,
    SpringDropdownOption<T> opt,
    double rowSlideDir,
  ) {
    final rm = index < _rowMotions.length ? _rowMotions[index] : null;
    final sVal = rm != null ? rm.s.x.clamp(0.0, 1.0) : 1.0;
    final dy = rm != null ? (1.0 - rm.s.x) * 14.0 * rowSlideDir : 0.0;
    final tickProgress = rm != null ? rm.k.x.clamp(0.0, 1.0) : 0.0;

    final effectiveOpacity =
        opt.disabled ? (sVal * 0.45) : sVal;

    return MouseRegion(
      onEnter: (_) {
        if (_open && !opt.disabled) _hoverRow(index);
      },
      child: Listener(
        onPointerDown: (_) {
          if (_open && !opt.disabled) _hoverRow(index);
        },
        child: GestureDetector(
          key: opt.itemKey,
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_open && !opt.disabled) {
              _pickOption(index);
            }
          },
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Opacity(
              opacity: effectiveOpacity,
              child: Container(
                height: _rowH,
                padding: const EdgeInsets.fromLTRB(12, 0, 10, 0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  children: [
                    if (opt.dotColor != null) ...[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: opt.dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 9),
                    ],
                    Expanded(
                      child: Text(
                        opt.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.1,
                          color: opt.soldOut
                              ? AppColors.textMuted
                              : AppColors.textPrimary,
                          decoration: opt.soldOut
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                    ),
                    if (opt.subLabel != null) ...[
                      const SizedBox(width: 6),
                      Text(
                        opt.subLabel!,
                        style: AppTypography.caption.copyWith(
                          color: AppColors.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 17,
                      height: 17,
                      child: CustomPaint(
                        painter: _CheckTickPainter(
                          progress: tickProgress,
                          color: AppColors.textPrimary,
                        ),
                      ),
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

class _SpringFrameNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

class _CheckTickPainter extends CustomPainter {
  const _CheckTickPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.001) return;

    final sx = size.width / 24.0;
    final sy = size.height / 24.0;

    final path = Path()
      ..moveTo(5 * sx, 12.5 * sy)
      ..lineTo(9.5 * sx, 17.0 * sy)
      ..lineTo(19.0 * sx, 7.5 * sy);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * sx
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final metric in path.computeMetrics()) {
      final extract = metric.extractPath(0.0, metric.length * progress);
      canvas.drawPath(extract, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CheckTickPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
