import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

enum PlateToastType {
  neutral,
  success,
  warning,
  error,
}

class _PlateToastEntry {
  _PlateToastEntry({
    required this.id,
    required this.message,
    required this.type,
    required this.duration,
  });

  final int id;
  final String message;
  final PlateToastType type;
  final Duration duration;
  bool isVisible = true;
  Timer? autoDismissTimer;
  Timer? removeTimer;

  void cancelTimers() {
    autoDismissTimer?.cancel();
    autoDismissTimer = null;
    removeTimer?.cancel();
    removeTimer = null;
  }
}

class _PlateToastController extends ChangeNotifier {
  static const int maxVisibleToasts = 3;

  final List<_PlateToastEntry> _entries = [];
  int _nextId = 0;

  List<_PlateToastEntry> get entries => List.unmodifiable(_entries);

  void show(
    String message, {
    PlateToastType type = PlateToastType.neutral,
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    final entry = _PlateToastEntry(
      id: ++_nextId,
      message: message,
      type: type,
      duration: duration,
    );
    _entries.insert(0, entry);
    entry.autoDismissTimer = Timer(duration, () => dismissById(entry.id));

    final visible = _entries.where((e) => e.isVisible).toList();
    var overflow = visible.length - maxVisibleToasts;
    while (overflow > 0) {
      _markDismissed(visible[visible.length - overflow].id);
      overflow--;
    }

    notifyListeners();
  }

  bool _markDismissed(int id) {
    final entry = _findEntry(id);
    if (entry == null || !entry.isVisible) return false;
    entry.autoDismissTimer?.cancel();
    entry.autoDismissTimer = null;
    entry.isVisible = false;
    entry.removeTimer?.cancel();
    entry.removeTimer = Timer(AppMotion.normal, () {
      _removeEntry(id);
    });
    return true;
  }

  void pauseAutoDismiss(int id) {
    final entry = _findEntry(id);
    if (entry == null) return;
    entry.autoDismissTimer?.cancel();
    entry.autoDismissTimer = null;
  }

  void resumeAutoDismiss(int id) {
    final entry = _findEntry(id);
    if (entry == null || !entry.isVisible) return;
    entry.autoDismissTimer?.cancel();
    entry.autoDismissTimer = Timer(entry.duration, () => dismissById(entry.id));
  }

  void dismissById(int id) {
    if (!_markDismissed(id)) return;
    notifyListeners();
  }

  void dismissImmediately(int id) {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index == -1) return;
    _entries[index].cancelTimers();
    _entries.removeAt(index);
    notifyListeners();
  }

  void reset() {
    for (final entry in _entries) {
      entry.cancelTimers();
    }
    _entries.clear();
    notifyListeners();
  }

  _PlateToastEntry? _findEntry(int id) {
    for (final entry in _entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  void _removeEntry(int id) {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index == -1) return;
    _entries[index].cancelTimers();
    _entries.removeAt(index);
    notifyListeners();
  }
}

/// 앱 전역에서 Context 없이 간편하게 호출할 수 있는 캡슐 토스트 유틸리티
abstract final class PlateToast {
  static final _PlateToastController _controller = _PlateToastController();

  static void show(
    String message, {
    PlateToastType type = PlateToastType.neutral,
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    _controller.show(message, type: type, duration: duration);
  }

  static void success(
    String message, {
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    show(message, type: PlateToastType.success, duration: duration);
  }

  static void warning(
    String message, {
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    show(message, type: PlateToastType.warning, duration: duration);
  }

  static void error(
    String message, {
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    show(message, type: PlateToastType.error, duration: duration);
  }

  static void reset() => _controller.reset();
}

/// `MaterialApp.builder` 등에 배치해 전역 토스트를 렌더링하는 호스트 위젯
class PlateToastHost extends StatelessWidget {
  const PlateToastHost({
    super.key,
    required this.child,
  });

  final Widget child;

  Color _dotColor(PlateToastType type) {
    switch (type) {
      case PlateToastType.neutral:
        return AppColors.primary;
      case PlateToastType.success:
        return AppColors.accent;
      case PlateToastType.warning:
        return AppColors.warning;
      case PlateToastType.error:
        return AppColors.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(
                top: 12,
                left: AppSpacing.md,
                right: AppSpacing.md,
              ),
              child: ListenableBuilder(
                listenable: PlateToast._controller,
                builder: (context, _) {
                  final entries = PlateToast._controller.entries;
                  if (entries.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      for (var i = 0; i < entries.length; i++)
                        _ToastCapsuleItem(
                          key: ValueKey(entries[i].id),
                          entry: entries[i],
                          stackIndex: i,
                          isLatest: i == 0,
                          dotColor: _dotColor(entries[i].type),
                          onDragStart: () => PlateToast._controller
                              .pauseAutoDismiss(entries[i].id),
                          onDragCancel: () => PlateToast._controller
                              .resumeAutoDismiss(entries[i].id),
                          onSwipeDismissed: () => PlateToast._controller
                              .dismissImmediately(entries[i].id),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ToastCapsuleItem extends StatefulWidget {
  const _ToastCapsuleItem({
    super.key,
    required this.entry,
    required this.stackIndex,
    required this.isLatest,
    required this.dotColor,
    required this.onDragStart,
    required this.onDragCancel,
    required this.onSwipeDismissed,
  });

  final _PlateToastEntry entry;
  final int stackIndex;
  final bool isLatest;
  final Color dotColor;
  final VoidCallback onDragStart;
  final VoidCallback onDragCancel;
  final VoidCallback onSwipeDismissed;

  @override
  State<_ToastCapsuleItem> createState() => _ToastCapsuleItemState();
}

class _ToastCapsuleItemState extends State<_ToastCapsuleItem>
    with TickerProviderStateMixin {
  static const double _swipeDismissDistance = 64.0;
  static const double _swipeDismissVelocity = 360.0;
  static const double _swipeFlyOutDistance = 260.0;

  late final AnimationController _appearController;
  late final CurvedAnimation _appearCurve;
  late final Animation<Offset> _slideAnimation;

  late final AnimationController _swipeController;
  late final CurvedAnimation _swipeCurve;
  Animation<double>? _swipeAnimation;
  late final AnimationController _glowController;
  late final Animation<double> _glowAnimation;
  late final Listenable _visualAnimation;

  final ValueNotifier<double> _dragDx = ValueNotifier<double>(0.0);
  late bool _lastIsVisible;
  bool _glowInitialized = false;
  bool _isDragging = false;
  bool _isSwipingOut = false;

  @override
  void initState() {
    super.initState();
    _lastIsVisible = widget.entry.isVisible;
    _appearController = AnimationController(
      vsync: this,
      duration: AppMotion.normal,
    );
    _appearCurve = CurvedAnimation(
      parent: _appearController,
      curve: AppMotion.standardCurve,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(_appearCurve);
    _appearController.forward();

    _swipeController = AnimationController(
      vsync: this,
      duration: AppMotion.fast,
    );
    _swipeCurve = CurvedAnimation(
      parent: _swipeController,
      curve: AppMotion.standardCurve,
    );
    _swipeController.addListener(_handleSwipeTick);

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 960),
    );
    _glowAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.25, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 22,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.15)
            .chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 24,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.15, end: 0.92)
            .chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 26,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.92, end: 0.35)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 28,
      ),
    ]).animate(_glowController);

    _visualAnimation = Listenable.merge([_appearCurve, _dragDx]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_glowInitialized) return;
    _glowInitialized = true;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _glowController.value = 1.0;
    } else {
      _glowController.forward();
    }
  }

  @override
  void didUpdateWidget(covariant _ToastCapsuleItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_lastIsVisible && !widget.entry.isVisible) {
      _appearController.reverse();
      _glowController.stop();
    }
    _lastIsVisible = widget.entry.isVisible;
  }

  @override
  void dispose() {
    _swipeController.removeListener(_handleSwipeTick);
    _swipeCurve.dispose();
    _swipeController.dispose();
    _glowController.dispose();
    _appearCurve.dispose();
    _appearController.dispose();
    _dragDx.dispose();
    super.dispose();
  }

  void _handleSwipeTick() {
    final anim = _swipeAnimation;
    if (anim != null && mounted) {
      _dragDx.value = anim.value;
    }
  }

  void _animateDragTo(double target, {bool dismissOnComplete = false}) {
    _swipeAnimation = Tween<double>(
      begin: _dragDx.value,
      end: target,
    ).animate(_swipeCurve);
    _swipeController.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      if (dismissOnComplete) {
        widget.onSwipeDismissed();
      }
    });
  }

  void _handleHorizontalDragStart(DragStartDetails details) {
    if (!widget.entry.isVisible || _isSwipingOut) return;
    _isDragging = true;
    _swipeController.stop();
    widget.onDragStart();
  }

  void _handleHorizontalDragUpdate(DragUpdateDetails details) {
    if (!widget.entry.isVisible || _isSwipingOut) return;
    _dragDx.value += details.delta.dx;
  }

  void _handleHorizontalDragEnd(DragEndDetails details) {
    if (!widget.entry.isVisible || _isSwipingOut) return;
    _isDragging = false;
    final velocity = details.primaryVelocity ?? 0.0;
    final dx = _dragDx.value;
    final shouldDismiss = dx.abs() >= _swipeDismissDistance ||
        velocity.abs() >= _swipeDismissVelocity;

    if (shouldDismiss) {
      final direction =
          velocity.abs() > 1.0 ? velocity.sign : (dx >= 0 ? 1.0 : -1.0);
      setState(() => _isSwipingOut = true);
      _animateDragTo(
        direction * _swipeFlyOutDistance,
        dismissOnComplete: true,
      );
    } else {
      widget.onDragCancel();
      _animateDragTo(0.0);
    }
  }

  void _handleHorizontalDragCancel() {
    if (!widget.entry.isVisible || _isSwipingOut || !_isDragging) return;
    _isDragging = false;
    widget.onDragCancel();
    _animateDragTo(0.0);
  }

  @override
  Widget build(BuildContext context) {
    final stackFade = (1.0 - widget.stackIndex * 0.08).clamp(0.76, 1.0);

    return IgnorePointer(
      ignoring: !widget.entry.isVisible || _isSwipingOut,
      child: ExcludeSemantics(
        excluding: !widget.entry.isVisible,
        child: Semantics(
          liveRegion: true,
          label: widget.entry.isVisible ? widget.entry.message : null,
          child: AnimatedBuilder(
            animation: _visualAnimation,
            builder: (context, child) {
              final dx = _dragDx.value;
              final swipeFade = (1.0 - (dx.abs() / 160.0)).clamp(0.0, 1.0);
              final opacity =
                  (_appearCurve.value * swipeFade * stackFade).clamp(
                0.0,
                1.0,
              );
              return Align(
                alignment: Alignment.topCenter,
                heightFactor: _appearCurve.value.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(dx, 0),
                  child: Opacity(
                    opacity: opacity,
                    child: child,
                  ),
                ),
              );
            },
            child: SlideTransition(
              position: _slideAnimation,
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragStart: _handleHorizontalDragStart,
                    onHorizontalDragUpdate: _handleHorizontalDragUpdate,
                    onHorizontalDragEnd: _handleHorizontalDragEnd,
                    onHorizontalDragCancel: _handleHorizontalDragCancel,
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _glowAnimation,
                        child: Material(
                          type: MaterialType.transparency,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                key: widget.isLatest
                                    ? const Key('plate_toast_dot')
                                    : Key('plate_toast_dot_${widget.entry.id}'),
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: widget.dotColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  widget.entry.message,
                                  style: AppTypography.label.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        builder: (context, child) {
                          final glow = _glowAnimation.value;
                          final isNeutral =
                              widget.entry.type == PlateToastType.neutral;
                          final innerAlpha = isNeutral
                              ? (0.12 + 0.18 * glow)
                              : (0.18 + 0.28 * glow);
                          final outerAlpha = isNeutral
                              ? (0.05 + 0.11 * glow)
                              : (0.08 + 0.16 * glow);
                          return Container(
                            key: widget.isLatest
                                ? const Key('plate_toast_capsule')
                                : Key('plate_toast_capsule_${widget.entry.id}'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusFull,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.scrim.withValues(alpha: 0.55),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                                BoxShadow(
                                  color: widget.dotColor
                                      .withValues(alpha: innerAlpha),
                                  blurRadius: 5 + 4 * glow,
                                  spreadRadius: 0.4 + 0.8 * glow,
                                  offset: Offset.zero,
                                ),
                                BoxShadow(
                                  color: widget.dotColor
                                      .withValues(alpha: outerAlpha),
                                  blurRadius: 14 + 8 * glow,
                                  spreadRadius: 1.2 * glow,
                                  offset: Offset.zero,
                                ),
                              ],
                            ),
                            child: child,
                          );
                        },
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
