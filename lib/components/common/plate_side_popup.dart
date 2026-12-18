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
  });

  final PlateSidePopupBuilder builder;
  final double widthFactor;
  final double? width;
  final String? title;
  final bool barrierDismissible;
  final bool showCloseButton;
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
        context.dependOnInheritedWidgetOfExactType<PlateSidePopupScope>();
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
  bool _lastIsOpen = false;
  PlateSidePopupRequest? _lastRequest;
  double _dragDismissOffset = 0.0; // 음수 방향(좌측으로 밀기)을 양수 크기로 저장
  int _dismissSeq = 0;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: AppMotion.page,
      value: widget.controller.isOpen ? 1.0 : 0.0,
    );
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
      _dragDismissOffset = 0.0;
      _dismissSeq++;
      _animController.value = _lastIsOpen ? 1.0 : 0.0;
    }
  }

  void _handleControllerChange() {
    final request = widget.controller.activeRequest;
    if (!identical(request, _lastRequest)) {
      _lastRequest = request;
      _dragDismissOffset = 0.0;
    }

    final isOpen = widget.controller.isOpen;
    if (isOpen == _lastIsOpen) return;
    _lastIsOpen = isOpen;

    if (isOpen) {
      _dismissSeq++;
      _dragDismissOffset = 0.0;
      _animController.animateTo(
        1.0,
        duration: AppMotion.page,
        curve: AppMotion.standardCurve,
      );
    } else {
      final seq = ++_dismissSeq;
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
          _dragDismissOffset = 0.0;
          widget.controller.clearAfterDismiss();
        }
      });
    }
  }

  void _closeFromDrag(double drawerWidth) {
    final startProgress = drawerWidth > 0
        ? (1.0 - _dragDismissOffset / drawerWidth).clamp(0.0, 1.0)
        : 0.0;
    _animController.value = startProgress;
    setState(() {
      _dragDismissOffset = 0.0;
    });
    widget.controller.close();
  }

  void _handleDragUpdate(DragUpdateDetails details, double drawerWidth) {
    final dx = details.delta.dx;
    setState(() {
      _dragDismissOffset =
          (_dragDismissOffset - dx).clamp(0.0, drawerWidth);
    });
  }

  void _handleDragEnd(DragEndDetails details, double drawerWidth) {
    final velocity = details.primaryVelocity ?? 0.0;
    if (velocity < -300 || _dragDismissOffset > drawerWidth * 0.28) {
      _closeFromDrag(drawerWidth);
    } else {
      setState(() {
        _dragDismissOffset = 0.0;
      });
    }
  }

  void _handleDragCancel() {
    if (_dragDismissOffset == 0.0) return;
    setState(() {
      _dragDismissOffset = 0.0;
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChange);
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
                        child: SizedBox(
                          width: drawerWidth,
                          height: constraints.maxHeight,
                          child: SafeArea(
                            right: false,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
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
                                                  GestureDetector(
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
                                // 우측 세로 드래그 핸들 영역 (좌측으로 밀어 닫기)
                                GestureDetector(
                                  key: const Key('plate_side_popup_drag_area'),
                                  behavior: HitTestBehavior.opaque,
                                  onHorizontalDragUpdate: (d) =>
                                      _handleDragUpdate(d, drawerWidth),
                                  onHorizontalDragEnd: (d) =>
                                      _handleDragEnd(d, drawerWidth),
                                  onHorizontalDragCancel: _handleDragCancel,
                                  child: SizedBox(
                                    width: 18,
                                    child: Center(
                                      child: Container(
                                        key: const Key(
                                          'plate_side_popup_drag_handle',
                                        ),
                                        width: 4,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: AppColors.borderStrong,
                                          borderRadius: BorderRadius.circular(
                                            AppSpacing.radiusFull,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );

                      return AnimatedBuilder(
                        animation: _animController,
                        child: drawerChild,
                        builder: (context, cachedDrawer) {
                          final p = _animController.value;
                          final dismissProgress = drawerWidth > 0
                              ? (1.0 - (_dragDismissOffset / drawerWidth))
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
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Transform.translate(
                                  offset: Offset(-_dragDismissOffset, 0),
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
