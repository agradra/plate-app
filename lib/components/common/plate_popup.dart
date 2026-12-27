import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import '../../state/popup_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// 하위 어느 탭/위젯에서든 `PlatePopupScope.of(context).open(...)`으로 팝업을 열 수 있는 Scope
class PlatePopupScope extends InheritedNotifier<PlatePopupController> {
  const PlatePopupScope({
    super.key,
    required PlatePopupController super.notifier,
    required super.child,
  });

  static PlatePopupController of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<PlatePopupScope>();
    assert(scope != null, 'PlatePopupScope가 상위 트리에 존재해야 합니다.');
    return scope!.notifier!;
  }

  static PlatePopupController? maybeOf(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<PlatePopupScope>()
        ?.notifier;
  }
}

/// 화면 아래에서 위로 슬라이드되며 올라오는 공용 팝업 호스트
/// - 팝업이 여러 개 열리면 각 인스턴스가 독립적으로 스택 위에 생성/제거됨
/// - 상단 얇은 드래그 핸들을 위/아래로 드래그해 상태바 직전 최대 높이 확장 및 닫기 가능
/// - 좌측 상단 X 버튼 · 중앙 제목 배치 (보더 없음, 상단 라운딩 항상 유지)
/// - 바깥 어두운 영역 터치, 시스템 뒤로가기/이전 버튼으로 최상단 팝업부터 닫힘
/// - 열려 있는 동안 하부 탭 전환 및 스와이프 차단
class PlatePopupHost extends StatelessWidget {
  const PlatePopupHost({
    super.key,
    required this.controller,
    required this.child,
    this.handleBack = true,
  });

  final PlatePopupController controller;
  final Widget child;
  final bool handleBack;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final entries = controller.entries;
        final isOpen = controller.isOpen;

        final content = Stack(
          children: [
            child,
            for (final entry in entries)
              Positioned.fill(
                key: ValueKey('plate_popup_entry_${entry.id}'),
                child: _PlatePopupOverlayItem(
                  entry: entry,
                  controller: controller,
                ),
              ),
          ],
        );

        if (!handleBack) return content;

        return PopScope(
          canPop: !isOpen,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && controller.isOpen) {
              controller.handleSystemBack();
            }
          },
          child: content,
        );
      },
    );
  }
}

class _PlatePopupOverlayItem extends StatefulWidget {
  const _PlatePopupOverlayItem({
    required this.entry,
    required this.controller,
  });

  final PlatePopupEntry entry;
  final PlatePopupController controller;

  @override
  State<_PlatePopupOverlayItem> createState() => _PlatePopupOverlayItemState();
}

enum _ScrollSheetMode {
  none,
  expanding,
  dismissing,
}

class _PlatePopupOverlayItemState extends State<_PlatePopupOverlayItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  final ValueNotifier<double> _dragDismissOffset = ValueNotifier<double>(0.0);
  late final Listenable _sheetAnimation;
  final GlobalKey _sheetMeasureKey = GlobalKey();
  late bool _lastIsVisible;
  double? _currentHeight;
  bool _isDragging = false;
  int _dismissSeq = 0;

  // 팝업 본문 스크롤 연동 확장/닫기 추적 상태
  int? _activeScrollPointer;
  VelocityTracker? _scrollVelocityTracker;
  _ScrollSheetMode _scrollSheetMode = _ScrollSheetMode.none;
  bool _isFallbackBodyDragging = false;
  bool _fallbackDragged = false;
  double _lastResolvedBaseHeight = 0.0;
  double _lastResolvedMaxHeight = 0.0;
  double _lastSheetHeight = 0.0;

  double _resolveBaseHeight(PlatePopupRequest request) => request.fitContent
      ? _measuredSheetHeight(_lastResolvedBaseHeight)
      : _lastResolvedBaseHeight;

  @override
  void initState() {
    super.initState();
    _lastIsVisible = widget.entry.isVisible;
    _animController = AnimationController(
      vsync: this,
      duration: AppMotion.page,
      value: 0.0,
    );
    _sheetAnimation = Listenable.merge([_animController, _dragDismissOffset]);
    if (_lastIsVisible) {
      _animController.animateTo(
        1.0,
        duration: AppMotion.page,
        curve: AppMotion.standardCurve,
      );
    }
  }

  @override
  void didUpdateWidget(covariant _PlatePopupOverlayItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isVisible = widget.entry.isVisible;
    if (isVisible == _lastIsVisible) return;
    _lastIsVisible = isVisible;

    if (isVisible) {
      _dismissSeq++;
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
        if (mounted && seq == _dismissSeq && !widget.entry.isVisible) {
          widget.controller.removeAfterDismiss(widget.entry.id);
        }
      });
    }
  }

  void _closeThis() {
    widget.controller.closeEntry(widget.entry.id);
  }

  double _measuredSheetHeight(double fallback) {
    final box =
        _sheetMeasureKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && box.size.height > 0) {
      return box.size.height;
    }
    return fallback;
  }

  void _closeFromDrag(double sheetHeight) {
    final startProgress = sheetHeight > 0
        ? (1.0 - _dragDismissOffset.value / sheetHeight).clamp(0.0, 1.0)
        : 0.0;
    _animController.value = startProgress;
    _dragDismissOffset.value = 0.0;
    if (_isDragging) {
      setState(() => _isDragging = false);
    }
    _closeThis();
  }

  void _handleDragUpdate({
    required DragUpdateDetails details,
    required double baseHeight,
    required double maxExpandedHeight,
  }) {
    final dy = details.delta.dy;
    double? nextHeight = _currentHeight;
    if (dy < 0) {
      // 위로 드래그: 먼저 내려가 있던 오프셋을 복원한 뒤, 최대 높이까지 확장
      final up = -dy;
      if (_dragDismissOffset.value > 0) {
        final consumed = up.clamp(0.0, _dragDismissOffset.value);
        _dragDismissOffset.value -= consumed;
        final remaining = up - consumed;
        if (remaining > 0) {
          nextHeight = ((nextHeight ?? baseHeight) + remaining)
              .clamp(baseHeight, maxExpandedHeight);
        }
      } else {
        nextHeight = ((nextHeight ?? baseHeight) + up)
            .clamp(baseHeight, maxExpandedHeight);
      }
    } else if (dy > 0) {
      // 아래로 드래그: 먼저 기본 높이까지 줄인 뒤, 1:1로 손가락을 따라 내려감
      final current =
          (nextHeight ?? baseHeight).clamp(baseHeight, maxExpandedHeight);
      if (current > baseHeight) {
        final shrink = dy.clamp(0.0, current - baseHeight);
        nextHeight = current - shrink;
        final remaining = dy - shrink;
        if (remaining > 0) {
          _dragDismissOffset.value =
              (_dragDismissOffset.value + remaining).clamp(0.0, current);
        }
      } else {
        _dragDismissOffset.value =
            (_dragDismissOffset.value + dy).clamp(0.0, baseHeight);
      }
    }
    if (nextHeight != _currentHeight) {
      setState(() => _currentHeight = nextHeight);
    }
  }

  void _handleDragEnd({
    required DragEndDetails details,
    required double baseHeight,
    required double maxExpandedHeight,
    required double sheetHeight,
  }) {
    final velocity = details.primaryVelocity ?? 0.0;

    if (_dragDismissOffset.value > 0) {
      if (velocity > 300 || _dragDismissOffset.value > sheetHeight * 0.28) {
        _closeFromDrag(sheetHeight);
      } else {
        _dragDismissOffset.value = 0.0;
        if (_isDragging) {
          setState(() => _isDragging = false);
        }
      }
      return;
    }

    final current = _currentHeight ?? baseHeight;
    if (velocity > 350) {
      if (current > baseHeight + 36 && baseHeight < maxExpandedHeight - 10) {
        setState(() {
          _isDragging = false;
          _currentHeight = baseHeight;
        });
      } else {
        setState(() => _isDragging = false);
        _closeThis();
      }
      return;
    }

    if (velocity < -350) {
      setState(() {
        _isDragging = false;
        _currentHeight = maxExpandedHeight;
      });
      return;
    }

    if (baseHeight < maxExpandedHeight - 10 &&
        current > baseHeight + (maxExpandedHeight - baseHeight) * 0.4) {
      setState(() {
        _isDragging = false;
        _currentHeight = maxExpandedHeight;
      });
      return;
    }

    setState(() {
      _isDragging = false;
      _currentHeight = baseHeight;
    });
  }

  void _handleDragCancel(double baseHeight) {
    if (!_isDragging && _dragDismissOffset.value == 0.0) return;
    _dragDismissOffset.value = 0.0;
    setState(() {
      _isDragging = false;
      if (_currentHeight != null && _currentHeight! < baseHeight) {
        _currentHeight = baseHeight;
      }
    });
  }

  void _handleBodyPointerDown(PointerDownEvent event) {
    if (_activeScrollPointer != null) return;
    _activeScrollPointer = event.pointer;
    _scrollVelocityTracker = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.position);
    _scrollSheetMode = _ScrollSheetMode.none;
  }

  void _handleBodyPointerMove(PointerMoveEvent event) {
    if (event.pointer != _activeScrollPointer) return;
    _scrollVelocityTracker?.addPosition(event.timeStamp, event.position);
  }

  void _handleBodyPointerUp(PointerUpEvent event) {
    if (event.pointer != _activeScrollPointer) return;
    _scrollVelocityTracker?.addPosition(event.timeStamp, event.position);
    _finishScrollSheetDrag(canceled: false);
    _activeScrollPointer = null;
    _scrollVelocityTracker = null;
  }

  void _handleBodyPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activeScrollPointer) return;
    _finishScrollSheetDrag(canceled: true);
    _activeScrollPointer = null;
    _scrollVelocityTracker = null;
  }

  void _finishScrollSheetDrag({required bool canceled}) {
    final mode = _scrollSheetMode;
    _scrollSheetMode = _ScrollSheetMode.none;
    if (mode == _ScrollSheetMode.none) return;

    final baseHeight = _resolveBaseHeight(widget.entry.request);
    final maxHeight = _lastResolvedMaxHeight;
    final sheetHeight = _measuredSheetHeight(_lastSheetHeight);

    if (canceled) {
      _handleDragCancel(baseHeight);
      return;
    }

    final velocityY =
        _scrollVelocityTracker?.getVelocity().pixelsPerSecond.dy ?? 0.0;

    if (mode == _ScrollSheetMode.expanding) {
      final current = _currentHeight ?? baseHeight;
      final shouldExpand =
          current > baseHeight + 48.0 || velocityY < -200.0;
      setState(() {
        _isDragging = false;
        _currentHeight = shouldExpand ? maxHeight : baseHeight;
      });
      return;
    }

    _handleDragEnd(
      details: DragEndDetails(
        velocity: Velocity(pixelsPerSecond: Offset(0, velocityY)),
        primaryVelocity: velocityY,
      ),
      baseHeight: baseHeight,
      maxExpandedHeight: maxHeight,
      sheetHeight: sheetHeight,
    );
  }

  bool _handleBodyScrollNotification(
    ScrollNotification notification,
    PlatePopupRequest request,
  ) {
    if (notification.metrics.axis != Axis.vertical) return false;

    final DragUpdateDetails? dragDetails;
    if (notification is ScrollUpdateNotification) {
      dragDetails = notification.dragDetails;
    } else if (notification is OverscrollNotification) {
      dragDetails = notification.dragDetails;
    } else {
      return false;
    }

    if (dragDetails == null || _activeScrollPointer == null) return false;

    final dy = dragDetails.delta.dy;
    if (dy == 0) return false;

    final metrics = notification.metrics;
    final position = notification.context != null
        ? Scrollable.maybeOf(notification.context!)?.position
        : null;
    final baseHeight = _resolveBaseHeight(request);
    final maxHeight = _lastResolvedMaxHeight;

    if (_scrollSheetMode == _ScrollSheetMode.none) {
      if (notification is ScrollUpdateNotification &&
          dy < 0 &&
          metrics.maxScrollExtent > 0.5 &&
          !request.fitContent &&
          request.allowExpand) {
        final current = _currentHeight ?? baseHeight;
        if (current < maxHeight - 1.0) {
          _scrollSheetMode = _ScrollSheetMode.expanding;
          _isDragging = true;
          _currentHeight ??= baseHeight;
        }
      } else if (dy > 0 && metrics.pixels <= 0.5) {
        final isTopOverscroll = notification is ScrollUpdateNotification ||
            (notification is OverscrollNotification &&
                notification.overscroll < 0);
        if (isTopOverscroll) {
          _scrollSheetMode = _ScrollSheetMode.dismissing;
          _isDragging = true;
          _currentHeight = _measuredSheetHeight(_lastSheetHeight);
        }
      }
    }

    if (_scrollSheetMode == _ScrollSheetMode.expanding) {
      if (dy < 0 || (_currentHeight ?? baseHeight) > baseHeight) {
        final prevHeight = _currentHeight ?? baseHeight;
        _handleDragUpdate(
          details: dragDetails,
          baseHeight: baseHeight,
          maxExpandedHeight: maxHeight,
        );
        final nextHeight = _currentHeight ?? baseHeight;
        final heightDelta = nextHeight - prevHeight;
        if (heightDelta != 0 && position != null) {
          // 팝업이 커진 픽셀만큼 스크롤 오프셋을 되돌려 확장 중 1:1 이동 유지
          position.correctPixels(
            (position.pixels - heightDelta)
                .clamp(position.minScrollExtent, position.maxScrollExtent),
          );
        }
      }
    } else if (_scrollSheetMode == _ScrollSheetMode.dismissing) {
      _handleDragUpdate(
        details: dragDetails,
        baseHeight: baseHeight,
        maxExpandedHeight: maxHeight,
      );
      if (_dragDismissOffset.value > 0 &&
          position != null &&
          position.pixels < 0) {
        position.correctPixels(0.0);
      }
    }

    return false;
  }

  @override
  void dispose() {
    _dragDismissOffset.dispose();
    _animController.dispose();
    super.dispose();
  }

  Widget _buildHeader(
    PlatePopupRequest request, {
    required double baseHeight,
    required double effectiveMaxHeight,
    required double sheetHeight,
  }) {
    return GestureDetector(
      key: const Key('plate_popup_drag_area'),
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) {
        final actual = _measuredSheetHeight(sheetHeight);
        setState(() {
          _isDragging = true;
          _currentHeight = actual;
        });
      },
      onVerticalDragUpdate: (details) {
        final resolvedBase =
            request.fitContent ? _measuredSheetHeight(baseHeight) : baseHeight;
        final resolvedMax = (!request.fitContent && request.allowExpand)
            ? effectiveMaxHeight
            : resolvedBase;
        _handleDragUpdate(
          details: details,
          baseHeight: resolvedBase,
          maxExpandedHeight: resolvedMax,
        );
      },
      onVerticalDragEnd: (details) {
        final resolvedBase =
            request.fitContent ? _measuredSheetHeight(baseHeight) : baseHeight;
        final resolvedMax = (!request.fitContent && request.allowExpand)
            ? effectiveMaxHeight
            : resolvedBase;
        _handleDragEnd(
          details: details,
          baseHeight: resolvedBase,
          maxExpandedHeight: resolvedMax,
          sheetHeight: _measuredSheetHeight(sheetHeight),
        );
      },
      onVerticalDragCancel: () => _handleDragCancel(
        request.fitContent ? _measuredSheetHeight(baseHeight) : baseHeight,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: (request.showCloseButton ||
                    request.trailingAction != null ||
                    request.title != null)
                ? AppSpacing.sm
                : AppSpacing.md,
          ),
          // 좌측 상단 X · 중앙 제목 · 우측 상단 선택적 액션
          if (request.showCloseButton ||
              request.trailingAction != null ||
              request.title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: SizedBox(
                height: 42,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (request.showCloseButton)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: _PopupCloseButton(onTap: _closeThis),
                      ),
                    if (request.title != null)
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: request.trailingAction != null ? 84 : 48,
                        ),
                        child: Text(
                          request.title!,
                          style: AppTypography.titleMedium,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (request.trailingAction != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: request.trailingAction!,
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.entry.request;
    return IgnorePointer(
      ignoring: !widget.entry.isVisible,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final topInset = MediaQuery.paddingOf(context).top;
          final minHeight = math.min(120.0, constraints.maxHeight);
          final maxExpandedHeight = (constraints.maxHeight - topInset)
              .clamp(minHeight, constraints.maxHeight);
          final baseHeight = request.height != null
              ? request.height!.clamp(minHeight, maxExpandedHeight)
              : (maxExpandedHeight *
                      (request.heightFactor ?? 0.6).clamp(0.15, 1.0))
                  .clamp(minHeight, maxExpandedHeight);
          final effectiveMaxHeight =
              request.allowExpand ? maxExpandedHeight : baseHeight;
          final sheetHeight =
              (_currentHeight ?? baseHeight).clamp(baseHeight, effectiveMaxHeight);
          _lastResolvedBaseHeight =
              request.fitContent ? _measuredSheetHeight(baseHeight) : baseHeight;
          _lastResolvedMaxHeight = (!request.fitContent && request.allowExpand)
              ? effectiveMaxHeight
              : _lastResolvedBaseHeight;
          _lastSheetHeight = sheetHeight;
          const topRadius = BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusLg),
          );

          final bodyContent = Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _handleBodyPointerDown,
            onPointerMove: _handleBodyPointerMove,
            onPointerUp: _handleBodyPointerUp,
            onPointerCancel: _handleBodyPointerCancel,
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) =>
                  _handleBodyScrollNotification(notification, request),
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragStart: (_) {
                  _isFallbackBodyDragging = true;
                  _fallbackDragged = false;
                  final actual = _measuredSheetHeight(_lastSheetHeight);
                  setState(() {
                    _isDragging = true;
                    _currentHeight = actual;
                  });
                },
                onVerticalDragUpdate: (details) {
                  if (details.delta.dy > 0 || _dragDismissOffset.value > 0) {
                    _fallbackDragged = true;
                    _handleDragUpdate(
                      details: details,
                      baseHeight: _resolveBaseHeight(request),
                      maxExpandedHeight: _lastResolvedMaxHeight,
                    );
                  }
                },
                onVerticalDragEnd: (details) {
                  final didDrag = _fallbackDragged;
                  _isFallbackBodyDragging = false;
                  _fallbackDragged = false;
                  if (!didDrag) {
                    _handleDragCancel(_resolveBaseHeight(request));
                    return;
                  }
                  _handleDragEnd(
                    details: details,
                    baseHeight: _resolveBaseHeight(request),
                    maxExpandedHeight: _lastResolvedMaxHeight,
                    sheetHeight: _measuredSheetHeight(_lastSheetHeight),
                  );
                },
                onVerticalDragCancel: () {
                  if (!_isFallbackBodyDragging) return;
                  _isFallbackBodyDragging = false;
                  _fallbackDragged = false;
                  _handleDragCancel(_resolveBaseHeight(request));
                },
                child: request.builder(context, _closeThis),
              ),
            ),
          );
          final headerWidget = _buildHeader(
            request,
            baseHeight: baseHeight,
            effectiveMaxHeight: effectiveMaxHeight,
            sheetHeight: sheetHeight,
          );

          // 시트 본체는 AnimatedBuilder의 child로 캐싱해 열기/닫기 매 프레임 리빌드 방지
          final Widget sheetChild = Material(
            key: const Key('plate_popup_sheet'),
            color: AppColors.surface,
            borderRadius: topRadius,
            clipBehavior: Clip.antiAlias,
            child: CustomPaint(
              foregroundPainter: _TopRoundedBorderPainter(
                radius: AppSpacing.radiusLg,
                color: AppColors.surfaceBorder,
              ),
              child: request.fitContent
                  ? ConstrainedBox(
                      key: _sheetMeasureKey,
                      constraints: BoxConstraints(
                        maxHeight: maxExpandedHeight,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: SafeArea(
                          top: false,
                          bottom: true,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              headerWidget,
                              Flexible(child: bodyContent),
                            ],
                          ),
                        ),
                      ),
                    )
                  : AnimatedContainer(
                      key: _sheetMeasureKey,
                      duration: _isDragging ? Duration.zero : AppMotion.normal,
                      curve: AppMotion.standardCurve,
                      width: double.infinity,
                      height: sheetHeight,
                      child: SafeArea(
                        top: false,
                        bottom: true,
                        child: Column(
                          children: [
                            headerWidget,
                            Expanded(child: bodyContent),
                          ],
                        ),
                      ),
                    ),
            ),
          );

          return AnimatedBuilder(
            animation: _sheetAnimation,
            child: sheetChild,
            builder: (context, cachedSheet) {
              final p = _animController.value;
              final dragOffset = _dragDismissOffset.value;
              final dismissProgress = dragOffset > 0
                  ? (() {
                      final measuredH = _measuredSheetHeight(sheetHeight);
                      return measuredH > 0
                          ? (1.0 - (dragOffset / measuredH)).clamp(0.0, 1.0)
                          : 1.0;
                    })()
                  : 1.0;

              return Stack(
                children: [
                  // 바깥 어두운 배경 (하부 탭/팝업 터치 차단 + 탭 시 현재 팝업만 닫기)
                  Positioned.fill(
                    child: GestureDetector(
                      key: const Key('plate_popup_scrim'),
                      behavior: HitTestBehavior.opaque,
                      onTap: request.barrierDismissible ? _closeThis : null,
                      child: ColoredBox(
                        color: AppColors.scrim.withValues(
                          alpha: 0.58 * p * dismissProgress,
                        ),
                      ),
                    ),
                  ),

                  // 아래에서 위로 올라오는 팝업 시트
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Transform.translate(
                      offset: Offset(0, dragOffset),
                      child: FractionalTranslation(
                        translation: Offset(0, 1.0 - p),
                        child: cachedSheet,
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _PopupCloseButton extends StatelessWidget {
  const _PopupCloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: const Key('plate_popup_close'),
      child: Semantics(
        button: true,
        label: '닫기',
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: const SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: Icon(
                Icons.close_rounded,
                size: 20,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopRoundedBorderPainter extends CustomPainter {
  const _TopRoundedBorderPainter({
    required this.radius,
    required this.color,
  });

  static const double _strokeWidth = 1.0;

  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const half = _strokeWidth / 2;
    final r = math.min(radius, size.width / 2);
    final path = Path()
      ..moveTo(half, r)
      ..arcToPoint(
        Offset(r, half),
        radius: Radius.circular(r - half),
        clockwise: true,
      )
      ..lineTo(size.width - r, half)
      ..arcToPoint(
        Offset(size.width - half, r),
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
  bool shouldRepaint(covariant _TopRoundedBorderPainter oldDelegate) {
    return oldDelegate.radius != radius || oldDelegate.color != color;
  }
}
