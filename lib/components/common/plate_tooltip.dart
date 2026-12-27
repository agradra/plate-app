import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_typography.dart';

/// 말풍선이 트리거 기준으로 표시되는 방향
enum PlateTooltipSide {
  top,
  bottom,
}

/// [PlateTooltip]을 외부에서 프로그래밍 방식으로 열거나 닫기 위한 컨트롤러
class PlateTooltipController {
  VoidCallback? _onShow;
  VoidCallback? _onHide;
  bool Function()? _isShowingGetter;

  bool get isShowing => _isShowingGetter?.call() ?? false;

  void show() => _onShow?.call();

  void hide() => _onHide?.call();

  void toggle() {
    if (isShowing) {
      hide();
    } else {
      show();
    }
  }

  void _attach({
    required VoidCallback onShow,
    required VoidCallback onHide,
    required bool Function() isShowing,
  }) {
    _onShow = onShow;
    _onHide = onHide;
    _isShowingGetter = isShowing;
  }

  void _detach(VoidCallback onShow) {
    if (!identical(_onShow, onShow)) return;
    _onShow = null;
    _onHide = null;
    _isShowingGetter = null;
  }
}

/// 트리거 위젯 위/아래에 꼬리 화살표가 달린 말풍선을 부드럽게 표시하는 공용 툴팁 컴포넌트
/// - 내부 텍스트 전환 효과 없이 가볍게 등장/퇴장 애니메이션만 수행
/// - 화면 좌우 여백을 자동 클램핑하면서도 꼬리 화살표는 항상 트리거 중심을 가리킴
class PlateTooltip extends StatefulWidget {
  const PlateTooltip({
    super.key,
    required this.child,
    this.message,
    this.content,
    this.controller,
    this.side = PlateTooltipSide.top,
    this.sideOffset = 10.0,
    this.autoDismissDuration = const Duration(milliseconds: 2800),
    this.dismissOnTapOutside = true,
    this.bubbleKey,
    this.maxWidth = 260.0,
    this.backgroundColor = AppColors.primary,
    this.textColor = AppColors.textOnAccent,
    this.borderColor,
    this.blurSigma = 0.0,
    this.showOnLongPress = false,
    this.onLongPressShow,
  }) : assert(
          message != null || content != null,
          'message 또는 content 중 하나는 반드시 제공해야 합니다.',
        );

  final Widget child;
  final String? message;
  final Widget? content;
  final PlateTooltipController? controller;
  final PlateTooltipSide side;
  final double sideOffset;
  final Duration? autoDismissDuration;
  final bool dismissOnTapOutside;
  final Key? bubbleKey;
  final double maxWidth;
  final Color backgroundColor;
  final Color textColor;
  final Color? borderColor;
  final double blurSigma;
  final bool showOnLongPress;
  final VoidCallback? onLongPressShow;

  @override
  State<PlateTooltip> createState() => _PlateTooltipState();
}

class _PlateTooltipState extends State<PlateTooltip>
    with SingleTickerProviderStateMixin {
  static const double _arrowWidth = 12.0;
  static const double _arrowHeight = 6.0;
  static const double _bubbleRadius = 10.0;
  static const double _edgeMargin = 12.0;

  final OverlayPortalController _overlayController = OverlayPortalController();
  final GlobalKey _triggerKey = GlobalKey();
  final GlobalKey _bubbleMeasureKey = GlobalKey();
  late final Object _tapRegionGroupId = Object();
  late final AnimationController _animController;

  Timer? _autoDismissTimer;
  bool _isVisible = false;
  Rect? _triggerRect;
  Size _viewportSize = Size.zero;
  Size? _bubbleSize;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    );
    _attachController(widget.controller);
  }

  @override
  void didUpdateWidget(covariant PlateTooltip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(show);
      _attachController(widget.controller);
    }
    if (oldWidget.message != widget.message ||
        oldWidget.content != widget.content ||
        oldWidget.maxWidth != widget.maxWidth) {
      _bubbleSize = null;
      if (_isVisible) {
        _scheduleBubbleMeasurement();
      }
    }
  }

  void _attachController(PlateTooltipController? controller) {
    controller?._attach(
      onShow: show,
      onHide: hide,
      isShowing: () => _isVisible,
    );
  }

  void _measureTrigger() {
    final box = _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    _triggerRect = box.localToGlobal(Offset.zero) & box.size;
    _viewportSize = MediaQuery.sizeOf(context);
  }

  void _scheduleBubbleMeasurement() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isVisible) return;
      final box =
          _bubbleMeasureKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      if (_bubbleSize != box.size) {
        setState(() => _bubbleSize = box.size);
      }
    });
  }

  void show() {
    if (!mounted) return;
    _autoDismissTimer?.cancel();
    _measureTrigger();
    if (_triggerRect == null) return;

    _isVisible = true;
    if (!_overlayController.isShowing) {
      _overlayController.show();
    }
    _scheduleBubbleMeasurement();

    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _animController.value = 1.0;
    } else {
      final simulation = SpringSimulation(
        AppMotion.expandSpring,
        _animController.value,
        1.0,
        _animController.velocity,
        tolerance: AppMotion.springTolerance,
      );
      _animController.animateWith(simulation);
    }

    final duration = widget.autoDismissDuration;
    if (duration != null) {
      _autoDismissTimer = Timer(duration, hide);
    }
    setState(() {});
  }

  void hide() {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    if (!_isVisible) return;
    _isVisible = false;

    if (!mounted) return;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _animController.value = 0.0;
      if (_overlayController.isShowing) {
        _overlayController.hide();
      }
      setState(() {});
      return;
    }

    _animController
        .animateTo(
      0.0,
      duration: AppMotion.fast,
      curve: Curves.easeOutCubic,
    )
        .whenComplete(() {
      if (mounted && !_isVisible && _overlayController.isShowing) {
        _overlayController.hide();
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    widget.controller?._detach(show);
    _animController.dispose();
    super.dispose();
  }

  Widget _buildOverlay(BuildContext context) {
    final trigger = _triggerRect;
    if (trigger == null) return const SizedBox.shrink();

    final viewport =
        _viewportSize == Size.zero ? MediaQuery.sizeOf(context) : _viewportSize;
    final resolvedSide = _resolveSide(trigger, viewport);
    final isTop = resolvedSide == PlateTooltipSide.top;

    final maxAllowedWidth =
        math.min(widget.maxWidth, math.max(120.0, viewport.width - _edgeMargin * 2));
    final bubbleWidth = _bubbleSize?.width ?? maxAllowedWidth;
    final rawLeft = trigger.center.dx - bubbleWidth / 2;
    final clampedLeft = rawLeft
        .clamp(
          _edgeMargin,
          math.max(_edgeMargin, viewport.width - _edgeMargin - bubbleWidth),
        )
        .toDouble();
    final arrowCenterX = (trigger.center.dx - clampedLeft)
        .clamp(
          _bubbleRadius + _arrowWidth / 2 + 2.0,
          math.max(
            _bubbleRadius + _arrowWidth / 2 + 2.0,
            bubbleWidth - _bubbleRadius - _arrowWidth / 2 - 2.0,
          ),
        )
        .toDouble();

    final double? top =
        isTop ? null : trigger.bottom + widget.sideOffset - _arrowHeight;
    final double? bottom = isTop
        ? (viewport.height - trigger.top) + widget.sideOffset - _arrowHeight
        : null;

    final innerContent = widget.content ??
        Text(
          widget.message!,
          style: AppTypography.caption.copyWith(
            color: widget.textColor,
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
        );

    final paddedContent = Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        isTop ? 8 : 8 + _arrowHeight,
        12,
        isTop ? 8 + _arrowHeight : 8,
      ),
      child: innerContent,
    );

    final Widget bubbleVisual;
    if (widget.blurSigma > 0) {
      bubbleVisual = CustomPaint(
        key: _bubbleMeasureKey,
        painter: _TooltipBubblePainter(
          pointDown: isTop,
          arrowCenterX: arrowCenterX,
          arrowWidth: _arrowWidth,
          arrowHeight: _arrowHeight,
          radius: _bubbleRadius,
          fillColor: widget.backgroundColor,
          borderColor: widget.borderColor,
          drawFill: false,
          drawBorder: false,
        ),
        foregroundPainter: _TooltipBubblePainter(
          pointDown: isTop,
          arrowCenterX: arrowCenterX,
          arrowWidth: _arrowWidth,
          arrowHeight: _arrowHeight,
          radius: _bubbleRadius,
          fillColor: widget.backgroundColor,
          borderColor: widget.borderColor,
          drawShadow: false,
          drawFill: false,
        ),
        child: ClipPath(
          clipper: _TooltipBubbleClipper(
            pointDown: isTop,
            arrowCenterX: arrowCenterX,
            arrowWidth: _arrowWidth,
            arrowHeight: _arrowHeight,
            radius: _bubbleRadius,
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: widget.blurSigma,
              sigmaY: widget.blurSigma,
            ),
            child: ColoredBox(
              color: widget.backgroundColor,
              child: paddedContent,
            ),
          ),
        ),
      );
    } else {
      bubbleVisual = CustomPaint(
        key: _bubbleMeasureKey,
        painter: _TooltipBubblePainter(
          pointDown: isTop,
          arrowCenterX: arrowCenterX,
          arrowWidth: _arrowWidth,
          arrowHeight: _arrowHeight,
          radius: _bubbleRadius,
          fillColor: widget.backgroundColor,
          borderColor: widget.borderColor,
        ),
        child: paddedContent,
      );
    }

    final bubbleBody = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxAllowedWidth),
      child: bubbleVisual,
    );

    final alignmentX = bubbleWidth > 0
        ? ((arrowCenterX / bubbleWidth) * 2.0 - 1.0).clamp(-1.0, 1.0)
        : 0.0;

    return Positioned(
      left: clampedLeft,
      top: top,
      bottom: bottom,
      child: TapRegion(
        groupId: _tapRegionGroupId,
        onTapOutside: widget.dismissOnTapOutside ? (_) => hide() : null,
        child: AnimatedBuilder(
          animation: _animController,
          child: Semantics(
            liveRegion: true,
            label: widget.message,
            child: GestureDetector(
              key: widget.bubbleKey ?? const Key('plate_tooltip_bubble'),
              onTap: hide,
              behavior: HitTestBehavior.opaque,
              child: Material(
                type: MaterialType.transparency,
                child: bubbleBody,
              ),
            ),
          ),
          builder: (context, child) {
            final t = _animController.value;
            final opacity = t.clamp(0.0, 1.0);
            final scale = 0.90 + 0.10 * t;
            final slideY = (1.0 - t) * (isTop ? 5.0 : -5.0);
            return IgnorePointer(
              ignoring: !_isVisible,
              child: Opacity(
                opacity: opacity,
                child: Transform.translate(
                  offset: Offset(0, slideY),
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment(alignmentX, isTop ? 1.0 : -1.0),
                    child: child,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  PlateTooltipSide _resolveSide(Rect trigger, Size viewport) {
    final estimatedH = (_bubbleSize?.height ?? 44.0) + widget.sideOffset + 12.0;
    if (widget.side == PlateTooltipSide.top && trigger.top < estimatedH) {
      return PlateTooltipSide.bottom;
    }
    if (widget.side == PlateTooltipSide.bottom &&
        viewport.height - trigger.bottom < estimatedH) {
      return PlateTooltipSide.top;
    }
    return widget.side;
  }

  void _handleLongPress() {
    HapticFeedback.selectionClick();
    widget.onLongPressShow?.call();
    show();
  }

  @override
  Widget build(BuildContext context) {
    Widget triggerChild = widget.child;
    if (widget.showOnLongPress) {
      triggerChild = Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) {
          if (_isVisible) hide();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onLongPress: _handleLongPress,
          child: triggerChild,
        ),
      );
    }

    return TapRegion(
      groupId: _tapRegionGroupId,
      child: OverlayPortal(
        controller: _overlayController,
        overlayChildBuilder: _buildOverlay,
        child: KeyedSubtree(
          key: _triggerKey,
          child: triggerChild,
        ),
      ),
    );
  }
}

Path _buildTooltipBubblePath({
  required Size size,
  required bool pointDown,
  required double arrowCenterX,
  required double arrowWidth,
  required double arrowHeight,
  required double radius,
}) {
  final w = size.width;
  final h = size.height;
  final top = pointDown ? 0.0 : arrowHeight;
  final bottom = pointDown ? h - arrowHeight : h;
  final r = math.min(radius, math.min(w / 2, (bottom - top) / 2));
  final halfArrow = arrowWidth / 2;
  final cx = arrowCenterX
      .clamp(
        r + halfArrow + 1.0,
        math.max(r + halfArrow + 1.0, w - r - halfArrow - 1.0),
      )
      .toDouble();

  final path = Path()..moveTo(r, top);

  if (!pointDown) {
    // 상단 꼬리 화살표
    path
      ..lineTo(cx - halfArrow, top)
      ..quadraticBezierTo(cx - 1.2, top - arrowHeight + 1.0, cx, 0.0)
      ..quadraticBezierTo(
        cx + 1.2,
        top - arrowHeight + 1.0,
        cx + halfArrow,
        top,
      );
  }

  path
    ..lineTo(w - r, top)
    ..arcToPoint(Offset(w, top + r), radius: Radius.circular(r))
    ..lineTo(w, bottom - r)
    ..arcToPoint(Offset(w - r, bottom), radius: Radius.circular(r));

  if (pointDown) {
    // 하단 꼬리 화살표
    path
      ..lineTo(cx + halfArrow, bottom)
      ..quadraticBezierTo(cx + 1.2, bottom + arrowHeight - 1.0, cx, h)
      ..quadraticBezierTo(
        cx - 1.2,
        bottom + arrowHeight - 1.0,
        cx - halfArrow,
        bottom,
      );
  }

  path
    ..lineTo(r, bottom)
    ..arcToPoint(Offset(0.0, bottom - r), radius: Radius.circular(r))
    ..lineTo(0.0, top + r)
    ..arcToPoint(Offset(r, top), radius: Radius.circular(r))
    ..close();

  return path;
}

class _TooltipBubbleClipper extends CustomClipper<Path> {
  const _TooltipBubbleClipper({
    required this.pointDown,
    required this.arrowCenterX,
    required this.arrowWidth,
    required this.arrowHeight,
    required this.radius,
  });

  final bool pointDown;
  final double arrowCenterX;
  final double arrowWidth;
  final double arrowHeight;
  final double radius;

  @override
  Path getClip(Size size) {
    return _buildTooltipBubblePath(
      size: size,
      pointDown: pointDown,
      arrowCenterX: arrowCenterX,
      arrowWidth: arrowWidth,
      arrowHeight: arrowHeight,
      radius: radius,
    );
  }

  @override
  bool shouldReclip(covariant _TooltipBubbleClipper oldClipper) {
    return oldClipper.pointDown != pointDown ||
        oldClipper.arrowCenterX != arrowCenterX ||
        oldClipper.arrowWidth != arrowWidth ||
        oldClipper.arrowHeight != arrowHeight ||
        oldClipper.radius != radius;
  }
}

/// 말풍선 본체와 꼬리 화살표를 단일 Path로 그려 1px 보더가 끊김 없이 이어지게 하는 페인터
class _TooltipBubblePainter extends CustomPainter {
  const _TooltipBubblePainter({
    required this.pointDown,
    required this.arrowCenterX,
    required this.arrowWidth,
    required this.arrowHeight,
    required this.radius,
    required this.fillColor,
    required this.borderColor,
    this.drawShadow = true,
    this.drawFill = true,
    this.drawBorder = true,
  });

  final bool pointDown;
  final double arrowCenterX;
  final double arrowWidth;
  final double arrowHeight;
  final double radius;
  final Color fillColor;
  final Color? borderColor;
  final bool drawShadow;
  final bool drawFill;
  final bool drawBorder;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = _buildTooltipBubblePath(
      size: size,
      pointDown: pointDown,
      arrowCenterX: arrowCenterX,
      arrowWidth: arrowWidth,
      arrowHeight: arrowHeight,
      radius: radius,
    );

    // 은은한 하단 그림자
    if (drawShadow) {
      canvas.save();
      canvas.translate(0, pointDown ? 6 : -4);
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.scrim.withValues(alpha: 0.42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.restore();
    }

    // 말풍선 배경 채우기
    if (drawFill) {
      canvas.drawPath(
        path,
        Paint()
          ..color = fillColor
          ..style = PaintingStyle.fill,
      );
    }

    // 선택적 1px 외곽선
    final strokeColor = borderColor;
    if (drawBorder && strokeColor != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = strokeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TooltipBubblePainter oldDelegate) {
    return oldDelegate.pointDown != pointDown ||
        oldDelegate.arrowCenterX != arrowCenterX ||
        oldDelegate.arrowWidth != arrowWidth ||
        oldDelegate.arrowHeight != arrowHeight ||
        oldDelegate.radius != radius ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.drawShadow != drawShadow ||
        oldDelegate.drawFill != drawFill ||
        oldDelegate.drawBorder != drawBorder;
  }
}
