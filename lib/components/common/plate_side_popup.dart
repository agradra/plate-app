import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../state/safe_change_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

typedef PlateSidePopupBuilder = Widget Function(
  BuildContext context,
  VoidCallback close,
);

/// 좌측에서 우측으로 슬라이드되는 세로형 사이드바 팝업 요청 명세
class PlateSidePopupRequest {
  const PlateSidePopupRequest({
    required this.builder,
    this.widthFactor = 0.78,
    this.width,
    this.title,
    this.barrierDismissible = true,
    this.showCloseButton = true,
    this.onClosed,
  });

  final PlateSidePopupBuilder builder;
  final double widthFactor;
  final double? width;
  final String? title;
  final bool barrierDismissible;
  final bool showCloseButton;
  final VoidCallback? onClosed;
}

/// 좌측 사이드바 팝업 열기/닫기 상태를 관리하는 컨트롤러
class PlateSidePopupController extends ChangeNotifier with SafeChangeNotifier {
  PlateSidePopupRequest? _activeRequest;
  bool _isVisible = false;

  bool get isOpen => _isVisible;
  PlateSidePopupRequest? get activeRequest => _activeRequest;

  void open(PlateSidePopupRequest request) {
    if (isDisposed) return;
    _activeRequest = request;
    _isVisible = true;
    safeNotify();
  }

  void close() {
    if (isDisposed || !_isVisible) return;
    _isVisible = false;
    safeNotify();
  }

  void clearAfterDismiss() {
    if (isDisposed || _isVisible || _activeRequest == null) return;
    _activeRequest = null;
    safeNotify();
  }
}

/// 하위 어느 탭/위젯에서든 `PlateSidePopupScope.of(context).open(...)`으로 사이드 팝업을 여는 Scope
class PlateSidePopupScope extends InheritedNotifier<PlateSidePopupController> {
  const PlateSidePopupScope({
    super.key,
    required PlateSidePopupController super.notifier,
    required super.child,
  });

  static PlateSidePopupController of(BuildContext context) {
    final scope =
        context.getInheritedWidgetOfExactType<PlateSidePopupScope>();
    assert(scope != null, 'PlateSidePopupScope가 상위 트리에 존재해야 합니다.');
    return scope!.notifier!;
  }
}

/// 좌측에서 우측으로 열리는 세로형 사이드바 팝업 호스트
/// - 우측 모서리 라운딩 + 우측 얇은 세로 드래그 핸들(좌측 드래그로 1:1 닫기)
/// - 바깥 어두운 영역 터치 및 시스템 뒤로가기로 닫힘
class PlateSidePopupHost extends StatefulWidget {
  const PlateSidePopupHost({
    super.key,
    required this.controller,
    required this.child,
    this.handleBack = true,
  });

  final PlateSidePopupController controller;
  final Widget child;
  final bool handleBack;

  @override
  State<PlateSidePopupHost> createState() => _PlateSidePopupHostState();
}

class _PlateSidePopupHostState extends State<PlateSidePopupHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  final ValueNotifier<double> _dragDismissOffset = ValueNotifier<double>(0.0);
  late final Listenable _drawerAnimation;
  bool _lastIsOpen = false;
  PlateSidePopupRequest? _lastRequest;
  int _dismissSeq = 0;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: AppMotion.page,
      value: widget.controller.isOpen ? 1.0 : 0.0,
    );
    _drawerAnimation = Listenable.merge([_animController, _dragDismissOffset]);
    _lastIsOpen = widget.controller.isOpen;
    _lastRequest = widget.controller.activeRequest;
    widget.controller.addListener(_handleControllerChange);
  }

  @override
  void didUpdateWidget(covariant PlateSidePopupHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChange);
      widget.controller.addListener(_handleControllerChange);
      _lastIsOpen = widget.controller.isOpen;
      _lastRequest = widget.controller.activeRequest;
      _dragDismissOffset.value = 0.0;
      _dismissSeq++;
      _animController.value = _lastIsOpen ? 1.0 : 0.0;
    }
  }

  void _handleControllerChange() {
    final request = widget.controller.activeRequest;
    final previousRequest = _lastRequest;
    final requestChanged = !identical(request, previousRequest);
    if (requestChanged) {
      _lastRequest = request;
      _dragDismissOffset.value = 0.0;
    }

    final isOpen = widget.controller.isOpen;
    if (isOpen == _lastIsOpen) return;
    _lastIsOpen = isOpen;

    if (isOpen) {
      final interruptedClosing = _animController.status == AnimationStatus.reverse;
      _dismissSeq++;
      _dragDismissOffset.value = 0.0;
      if (interruptedClosing && requestChanged) {
        previousRequest?.onClosed?.call();
      }
      _animController.animateTo(
        1.0,
        duration: AppMotion.page,
        curve: AppMotion.standardCurve,
      );
    } else {
      final seq = ++_dismissSeq;
      final closingRequest = _lastRequest;
      final startProgress = _animController.value;
      final durationMs = (AppMotion.page.inMilliseconds * startProgress)
          .round()
          .clamp(110, AppMotion.page.inMilliseconds);
      _animController
          .animateTo(
        0.0,
        duration: Duration(milliseconds: durationMs),
        curve: Curves.easeOutCubic,
      )
          .whenComplete(() {
        if (mounted && seq == _dismissSeq && !widget.controller.isOpen) {
          _dragDismissOffset.value = 0.0;
          widget.controller.clearAfterDismiss();
          closingRequest?.onClosed?.call();
        }
      });
    }
  }

  void _closeFromDrag(double drawerWidth) {
    final startProgress = drawerWidth > 0
        ? (1.0 - _dragDismissOffset.value / drawerWidth).clamp(0.0, 1.0)
        : 0.0;
    _animController.value = startProgress;
    _dragDismissOffset.value = 0.0;
    widget.controller.close();
  }

  void _handleDragUpdate(DragUpdateDetails details, double drawerWidth) {
    final dx = details.delta.dx;
    _dragDismissOffset.value =
        (_dragDismissOffset.value - dx).clamp(0.0, drawerWidth);
  }

  void _handleDragEnd(DragEndDetails details, double drawerWidth) {
    final velocity = details.primaryVelocity ?? 0.0;
    if (velocity < -300 || _dragDismissOffset.value > drawerWidth * 0.28) {
      _closeFromDrag(drawerWidth);
    } else {
      _dragDismissOffset.value = 0.0;
    }
  }

  void _handleDragCancel() {
    if (_dragDismissOffset.value == 0.0) return;
    _dragDismissOffset.value = 0.0;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChange);
    _dragDismissOffset.dispose();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final request = widget.controller.activeRequest;
        final isOpen = widget.controller.isOpen;

        final content = Stack(
          children: [
            widget.child,
            if (request != null)
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !isOpen,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final minExplicitWidth =
                          math.min(180.0, constraints.maxWidth);
                      final minFactorWidth =
                          math.min(220.0, constraints.maxWidth);
                      final drawerWidth = request.width != null
                          ? request.width!
                              .clamp(minExplicitWidth, constraints.maxWidth)
                          : (constraints.maxWidth *
                                  request.widthFactor.clamp(0.4, 0.95))
                              .clamp(minFactorWidth, constraints.maxWidth);

                      final topInset = MediaQuery.paddingOf(context).top;
                      final drawerHeight =
                          math.max(0.0, constraints.maxHeight - topInset);
                      final bodyContent = request.builder(
                        context,
                        widget.controller.close,
                      );

                      final Widget drawerChild = Material(
                        key: const Key('plate_side_popup_sheet'),
                        color: AppColors.surface,
                        borderRadius: const BorderRadius.horizontal(
                          right: Radius.circular(AppSpacing.radiusLg),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: CustomPaint(
                          foregroundPainter: const _SideRoundedBorderPainter(
                            radius: AppSpacing.radiusLg,
                            color: AppColors.surfaceBorder,
                          ),
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onHorizontalDragUpdate: (d) =>
                                _handleDragUpdate(d, drawerWidth),
                            onHorizontalDragEnd: (d) =>
                                _handleDragEnd(d, drawerWidth),
                            onHorizontalDragCancel: _handleDragCancel,
                            child: SizedBox(
                              width: drawerWidth,
                              height: drawerHeight,
                              child: SafeArea(
                                top: false,
                                right: false,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (request.showCloseButton ||
                                        request.title != null)
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          AppSpacing.md,
                                          AppSpacing.sm,
                                          AppSpacing.xs,
                                          AppSpacing.sm,
                                        ),
                                        child: SizedBox(
                                          height: 40,
                                          child: Row(
                                            children: [
                                              if (request.showCloseButton)
                                                Semantics(
                                                  button: true,
                                                  label: '닫기',
                                                  child: GestureDetector(
                                                    key: const Key(
                                                      'plate_side_popup_close',
                                                    ),
                                                    onTap: widget
                                                        .controller.close,
                                                    behavior:
                                                        HitTestBehavior.opaque,
                                                    child: const SizedBox(
                                                      width: 36,
                                                      height: 36,
                                                      child: Center(
                                                        child: Icon(
                                                          Icons.close_rounded,
                                                          size: 20,
                                                          color: AppColors
                                                              .textPrimary,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              if (request.title != null) ...[
                                                if (request.showCloseButton)
                                                  const SizedBox(
                                                    width: AppSpacing.xs,
                                                  ),
                                                Expanded(
                                                  child: Text(
                                                    request.title!,
                                                    style: AppTypography
                                                        .titleMedium,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ] else
                                                const Spacer(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    Expanded(child: bodyContent),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );

                      return AnimatedBuilder(
                        animation: _drawerAnimation,
                        child: drawerChild,
                        builder: (context, cachedDrawer) {
                          final p = _animController.value;
                          final dragOffset = _dragDismissOffset.value;
                          final dismissProgress = drawerWidth > 0
                              ? (1.0 - (dragOffset / drawerWidth))
                                  .clamp(0.0, 1.0)
                              : 1.0;

                          return Stack(
                            children: [
                              Positioned.fill(
                                child: GestureDetector(
                                  key: const Key('plate_side_popup_scrim'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: request.barrierDismissible
                                      ? widget.controller.close
                                      : null,
                                  child: ColoredBox(
                                    color: AppColors.scrim.withValues(
                                      alpha: 0.58 * p * dismissProgress,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: topInset,
                                left: 0,
                                bottom: 0,
                                child: Transform.translate(
                                  offset: Offset(-dragOffset, 0),
                                  child: FractionalTranslation(
                                    translation: Offset(p - 1.0, 0),
                                    child: cachedDrawer,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
          ],
        );

        if (!widget.handleBack) return content;

        return PopScope(
          canPop: !isOpen,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && widget.controller.isOpen) {
              widget.controller.close();
            }
          },
          child: content,
        );
      },
    );
  }
}

class _SideRoundedBorderPainter extends CustomPainter {
  const _SideRoundedBorderPainter({
    required this.radius,
    required this.color,
  });

  static const double _strokeWidth = 1.0;

  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    const half = _strokeWidth / 2;
    final r = math.min(radius, math.min(size.width, size.height / 2));
    if (r <= half) return;
    final path = Path()
      ..moveTo(0, half)
      ..lineTo(size.width - r, half)
      ..arcToPoint(
        Offset(size.width - half, r),
        radius: Radius.circular(r - half),
        clockwise: true,
      )
      ..lineTo(size.width - half, size.height - r)
      ..arcToPoint(
        Offset(size.width - r, size.height - half),
        radius: Radius.circular(r - half),
        clockwise: true,
      );

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SideRoundedBorderPainter oldDelegate) {
    return oldDelegate.radius != radius || oldDelegate.color != color;
  }
}
