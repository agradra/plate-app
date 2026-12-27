import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';

/// `LiquidGooeyMenu`에서 `+` 버튼 클릭 시 방사형으로 펼쳐지는 개별 액션 아이템
class GooeyMenuItem {
  const GooeyMenuItem({
    this.key,
    required this.offset,
    this.icon,
    this.iconBuilder,
    required this.label,
    required this.onTap,
    this.delay = Duration.zero,
  }) : assert(
          icon != null || iconBuilder != null,
          'icon 또는 iconBuilder 중 하나는 필수입니다.',
        );

  final Key? key;
  final Offset offset;
  final IconData? icon;
  final Widget Function(BuildContext context, Color color)? iconBuilder;
  final String label;
  final VoidCallback onTap;
  final Duration delay;
}

/// `liquid-gooey` 스타일의 메타볼(유체) 블러 + 알파 대비 필터를 이용해
/// `+` 버튼에서 여러 원형 버튼이 녹아 떨어지며 펼쳐지는 공용 컴포넌트
class LiquidGooeyMenu extends StatefulWidget {
  const LiquidGooeyMenu({
    super.key,
    required this.items,
    this.buttonSize = 42.0,
    this.itemSize = 42.0,
    this.triggerIconSize = 24.0,
    this.blur = 6.0,
    this.contrast = 18.0,
    this.edgePadding = 16.0,
    this.fill,
    this.iconColor,
    this.boxShadow,
    this.spring = AppMotion.bouncySpring,
    this.triggerKey = const Key('gooey_menu_trigger'),
    this.onOpenChanged,
  });

  final List<GooeyMenuItem> items;
  final double buttonSize;
  final double itemSize;
  final double triggerIconSize;
  final double blur;
  final double contrast;
  final double edgePadding;
  final Color? fill;
  final Color? iconColor;
  final List<BoxShadow>? boxShadow;
  final SpringDescription spring;
  final Key? triggerKey;
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<LiquidGooeyMenu> createState() => _LiquidGooeyMenuState();
}

class _LiquidGooeyMenuState extends State<LiquidGooeyMenu>
    with TickerProviderStateMixin {
  bool _isOpen = false;
  late List<AnimationController> _itemControllers;
  late final AnimationController _triggerController;
  late Listenable _mergedAnimation;
  final Set<Timer> _pendingTimers = <Timer>{};

  @override
  void initState() {
    super.initState();
    _triggerController = AnimationController.unbounded(vsync: this, value: 0.0);
    _itemControllers = _createItemControllers();
    _mergedAnimation = Listenable.merge([_triggerController, ..._itemControllers]);
  }

  List<AnimationController> _createItemControllers() {
    return List.generate(
      widget.items.length,
      (_) => AnimationController.unbounded(vsync: this, value: 0.0),
    );
  }

  double? _cachedContrast;
  ColorFilter? _cachedColorFilter;
  double? _cachedBlur;
  ImageFilter? _cachedImageFilter;

  ColorFilter _resolveColorFilter() {
    if (_cachedContrast != widget.contrast || _cachedColorFilter == null) {
      _cachedContrast = widget.contrast;
      _cachedColorFilter = ColorFilter.matrix(<double>[
        1, 0, 0, 0, 0,
        0, 1, 0, 0, 0,
        0, 0, 1, 0, 0,
        0, 0, 0, widget.contrast, -widget.contrast * 0.42 * 255.0,
      ]);
    }
    return _cachedColorFilter!;
  }

  ImageFilter _resolveImageFilter() {
    if (_cachedBlur != widget.blur || _cachedImageFilter == null) {
      _cachedBlur = widget.blur;
      _cachedImageFilter = ImageFilter.blur(
        sigmaX: widget.blur,
        sigmaY: widget.blur,
        tileMode: TileMode.decal,
      );
    }
    return _cachedImageFilter!;
  }

  @override
  void didUpdateWidget(covariant LiquidGooeyMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.length != _itemControllers.length) {
      final wasOpen = _isOpen;
      _cancelPendingTimers();
      for (final controller in _itemControllers) {
        controller.dispose();
      }
      _itemControllers = _createItemControllers();
      _mergedAnimation =
          Listenable.merge([_triggerController, ..._itemControllers]);
      _isOpen = false;
      _triggerController.value = 0.0;
      if (wasOpen) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onOpenChanged?.call(false);
        });
      }
    }
  }

  void _cancelPendingTimers() {
    for (final timer in _pendingTimers) {
      timer.cancel();
    }
    _pendingTimers.clear();
  }

  void _animateWithSpring(AnimationController controller, double target) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final useReduced = disableAnimations || target == 0.0;
    final effectiveSpring =
        useReduced ? AppMotion.reducedOf(widget.spring) : widget.spring;
    final initialVelocity =
        target == 0.0 ? math.max(0.0, controller.velocity) : controller.velocity;

    final simulation = SpringSimulation(
      effectiveSpring,
      controller.value,
      target,
      initialVelocity,
      tolerance: AppMotion.springTolerance,
    );
    controller.animateWith(simulation);
  }

  void _setOpen(bool nextOpen) {
    if (_isOpen == nextOpen) return;
    _cancelPendingTimers();

    setState(() {
      _isOpen = nextOpen;
    });

    widget.onOpenChanged?.call(nextOpen);

    _animateWithSpring(_triggerController, nextOpen ? 1.0 : 0.0);

    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    for (var i = 0; i < widget.items.length; i++) {
      final controller = _itemControllers[i];
      final item = widget.items[i];

      if (nextOpen && item.delay > Duration.zero && !disableAnimations) {
        late final Timer timer;
        timer = Timer(item.delay, () {
          _pendingTimers.remove(timer);
          if (!mounted || !_isOpen) return;
          _animateWithSpring(controller, 1.0);
        });
        _pendingTimers.add(timer);
      } else {
        _animateWithSpring(controller, nextOpen ? 1.0 : 0.0);
      }
    }
  }

  @override
  void dispose() {
    _cancelPendingTimers();
    _triggerController.dispose();
    for (final controller in _itemControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveFill = widget.fill ?? AppColors.primary;
    final effectiveIconColor = widget.iconColor ?? AppColors.textOnAccent;

    // 스프링 오버슈트(약 1.15배)까지 블러가 잘리지 않도록 바운딩 박스 계산
    const overshootAllowance = 1.15;
    var minX = 0.0;
    var maxX = 0.0;
    var minY = 0.0;
    var maxY = 0.0;

    for (final item in widget.items) {
      final ox = item.offset.dx * overshootAllowance;
      final oy = item.offset.dy * overshootAllowance;
      minX = math.min(minX, math.min(0.0, ox));
      maxX = math.max(maxX, math.max(0.0, ox));
      minY = math.min(minY, math.min(0.0, oy));
      maxY = math.max(maxY, math.max(0.0, oy));
    }

    final maxRadius = math.max(widget.buttonSize, widget.itemSize) / 2;
    final anchorX = -minX + maxRadius + widget.edgePadding;
    final anchorY = -minY + maxRadius + widget.edgePadding;
    final totalWidth = (maxX - minX) + maxRadius * 2 + widget.edgePadding * 2;
    final totalHeight = (maxY - minY) + maxRadius * 2 + widget.edgePadding * 2;

    final gooeyMatrix = _resolveColorFilter();
    final gooeyBlur = _resolveImageFilter();

    return SizedBox(
      width: totalWidth,
      height: totalHeight,
      child: AnimatedBuilder(
        animation: _mergedAnimation,
        builder: (context, _) {
          final isIdleClosed = !_isOpen &&
              !_triggerController.isAnimating &&
              _triggerController.value.abs() < 0.005 &&
              _itemControllers.every(
                (c) => !c.isAnimating && c.value.abs() < 0.005,
              );

          return Stack(
            clipBehavior: Clip.none,
            children: [
              // 0. 미세 그림자 레이어 (Gooey 알파 필터 바깥에 배치해 블러가 잘리지 않게 유지)
              if (widget.boxShadow != null && widget.boxShadow!.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        if (!isIdleClosed)
                          for (var i = 0; i < widget.items.length; i++)
                            _buildShadowBlob(
                              centerX: anchorX +
                                  widget.items[i].offset.dx *
                                      math.max(0.0, _itemControllers[i].value),
                              centerY: anchorY +
                                  widget.items[i].offset.dy *
                                      math.max(0.0, _itemControllers[i].value),
                              diameter: widget.itemSize *
                                  (0.7 +
                                      0.3 *
                                          math
                                              .max(0.0, _itemControllers[i].value)
                                              .clamp(0.0, 1.0)),
                              opacity: math
                                  .max(0.0, _itemControllers[i].value)
                                  .clamp(0.0, 1.0),
                              fill: effectiveFill,
                              boxShadow: widget.boxShadow!,
                            ),
                        _buildShadowBlob(
                          centerX: anchorX,
                          centerY: anchorY,
                          diameter: widget.buttonSize,
                          opacity: 1.0,
                          fill: effectiveFill,
                          boxShadow: widget.boxShadow!,
                        ),
                      ],
                    ),
                  ),
                ),

              // 1. Gooey 실루엣 레이어 (완전히 닫혀 정지한 상태에서는 GPU 블러 레이어 생략)
              if (isIdleClosed)
                _buildGooeyBlob(
                  centerX: anchorX,
                  centerY: anchorY,
                  diameter: widget.buttonSize,
                  color: effectiveFill,
                )
              else
                Positioned.fill(
                  child: IgnorePointer(
                    child: ColorFiltered(
                      colorFilter: gooeyMatrix,
                      child: ImageFiltered(
                        imageFilter: gooeyBlur,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            for (var i = 0; i < widget.items.length; i++)
                              _buildItemBlob(
                                item: widget.items[i],
                                rawT: _itemControllers[i].value,
                                anchorX: anchorX,
                                anchorY: anchorY,
                                color: effectiveFill,
                              ),
                            _buildGooeyBlob(
                              centerX: anchorX,
                              centerY: anchorY,
                              diameter: widget.buttonSize,
                              color: effectiveFill,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // 2. 선명한 아이콘 & 터치 레이어 (닫힘 유휴 시 Offstage로 숨기되 아이콘 컨트롤러 연결 유지)
              for (var i = 0; i < widget.items.length; i++)
                _buildCrispItemButton(
                  item: widget.items[i],
                  rawT: _itemControllers[i].value,
                  anchorX: anchorX,
                  anchorY: anchorY,
                  iconColor: effectiveIconColor,
                  offstage: isIdleClosed,
                ),

              // 메인 + 트리거 버튼
              Positioned(
                left: anchorX - widget.buttonSize / 2,
                top: anchorY - widget.buttonSize / 2,
                width: widget.buttonSize,
                height: widget.buttonSize,
                child: Semantics(
                  button: true,
                  label: _isOpen ? '메뉴 닫기' : '빠른 추가',
                  child: GestureDetector(
                    key: widget.triggerKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _setOpen(!_isOpen),
                    child: Center(
                      child: Transform.rotate(
                        angle: _triggerController.value * (math.pi / 4),
                        child: Icon(
                          Icons.add_rounded,
                          size: widget.triggerIconSize,
                          color: effectiveIconColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildItemBlob({
    required GooeyMenuItem item,
    required double rawT,
    required double anchorX,
    required double anchorY,
    required Color color,
  }) {
    final posT = math.max(0.0, rawT);
    return _buildGooeyBlob(
      centerX: anchorX + item.offset.dx * posT,
      centerY: anchorY + item.offset.dy * posT,
      diameter: widget.itemSize * (0.7 + 0.3 * posT.clamp(0.0, 1.0)),
      color: color,
    );
  }

  Widget _buildShadowBlob({
    required double centerX,
    required double centerY,
    required double diameter,
    required double opacity,
    required Color fill,
    required List<BoxShadow> boxShadow,
  }) {
    if (opacity <= 0.01) return const SizedBox.shrink();
    final scaledShadows = opacity >= 0.99
        ? boxShadow
        : [
            for (final s in boxShadow)
              s.copyWith(
                color: s.color.withValues(alpha: (s.color.a * opacity).clamp(0.0, 1.0)),
              ),
          ];
    return Positioned(
      left: centerX - diameter / 2,
      top: centerY - diameter / 2,
      width: diameter,
      height: diameter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          shape: BoxShape.circle,
          boxShadow: scaledShadows,
        ),
      ),
    );
  }

  Widget _buildGooeyBlob({
    required double centerX,
    required double centerY,
    required double diameter,
    required Color color,
  }) {
    return Positioned(
      left: centerX - diameter / 2,
      top: centerY - diameter / 2,
      width: diameter,
      height: diameter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  Widget _buildCrispItemButton({
    required GooeyMenuItem item,
    required double rawT,
    required double anchorX,
    required double anchorY,
    required Color iconColor,
    required bool offstage,
  }) {
    final posT = math.max(0.0, rawT);
    final iconOpacity = ((posT - 0.25) / 0.55).clamp(0.0, 1.0);
    final centerX = anchorX + item.offset.dx * posT;
    final centerY = anchorY + item.offset.dy * posT;

    return Positioned(
      left: centerX - widget.itemSize / 2,
      top: centerY - widget.itemSize / 2,
      width: widget.itemSize,
      height: widget.itemSize,
      child: Offstage(
        offstage: offstage,
        child: IgnorePointer(
          ignoring: !_isOpen,
          child: ExcludeSemantics(
            excluding: !_isOpen,
            child: Opacity(
              opacity: iconOpacity,
              child: Semantics(
                button: true,
                label: item.label,
                child: GestureDetector(
                  key: item.key,
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _setOpen(false);
                    item.onTap();
                  },
                  child: Center(
                    child: item.iconBuilder != null
                        ? item.iconBuilder!(context, iconColor)
                        : Icon(
                            item.icon,
                            size: 18,
                            color: iconColor,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
