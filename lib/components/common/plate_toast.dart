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

class _PlateToastController extends ChangeNotifier {
  String? _message;
  PlateToastType _type = PlateToastType.neutral;
  bool _isVisible = false;
  Timer? _timer;

  String? get message => _message;
  PlateToastType get type => _type;
  bool get isVisible => _isVisible;

  void show(
    String message, {
    PlateToastType type = PlateToastType.neutral,
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    _timer?.cancel();
    _message = message;
    _type = type;
    _isVisible = true;
    notifyListeners();
    _timer = Timer(duration, dismiss);
  }

  void dismiss() {
    _timer?.cancel();
    _timer = null;
    if (!_isVisible) return;
    _isVisible = false;
    notifyListeners();
  }

  void reset() {
    _timer?.cancel();
    _timer = null;
    _message = null;
    _type = PlateToastType.neutral;
    _isVisible = false;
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

  static void dismiss() => _controller.dismiss();

  static void reset() => _controller.reset();
}

/// `MaterialApp.builder` 등에 배치해 전역 토스트를 렌더링하는 호스트 위젯
class PlateToastHost extends StatelessWidget {
  const PlateToastHost({
    super.key,
    required this.child,
  });

  final Widget child;

  Color? _dotColor(PlateToastType type) {
    switch (type) {
      case PlateToastType.neutral:
        return null;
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
        Positioned.fill(
          child: IgnorePointer(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(
                  top: 12,
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ListenableBuilder(
                    listenable: PlateToast._controller,
                    builder: (context, _) {
                      final message = PlateToast._controller.message;
                      if (message == null) {
                        return const SizedBox.shrink();
                      }
                      final isVisible = PlateToast._controller.isVisible;
                      final dotColor = _dotColor(PlateToast._controller.type);

                      return ExcludeSemantics(
                        excluding: !isVisible,
                        child: Semantics(
                          liveRegion: true,
                          label: isVisible ? message : null,
                          child: AnimatedSlide(
                            offset:
                                isVisible ? Offset.zero : const Offset(0, -0.35),
                            duration: AppMotion.normal,
                            curve: AppMotion.standardCurve,
                            child: AnimatedOpacity(
                              opacity: isVisible ? 1.0 : 0.0,
                              duration: AppMotion.normal,
                              curve: AppMotion.standardCurve,
                              child: Container(
                                key: const Key('plate_toast_capsule'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusFull,
                                  ),
                                  border:
                                      Border.all(color: AppColors.borderStrong),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.scrim
                                          .withValues(alpha: 0.55),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                              child: Material(
                                type: MaterialType.transparency,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (dotColor != null) ...[
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: dotColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Flexible(
                                      child: Text(
                                        message,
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
                            ),
                          ),
                        ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
