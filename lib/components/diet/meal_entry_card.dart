import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../models/meal_entry.dart';
import '../../models/meal_nutrition.dart';
import '../../models/nutrient_type.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/icons/trash_icon.dart';

/// 메인 식단 목록과 즐겨찾기 팝업이 공유하는 공용 식단 블럭 카드
/// - 상단 좌측: 음식 이름 + 선택적 메모
/// - 상단 우측: 칼로리 수치(kcal)
/// - 하단: 일일 목표치 대비 탄단지 점유율 비율의 가로 분할 바
class MealBlockCard extends StatelessWidget {
  const MealBlockCard({
    super.key,
    required this.id,
    required this.name,
    required this.nutrition,
    required this.settings,
    this.memo,
    this.backgroundColor = AppColors.surface,
    this.borderRadius,
    this.border,
    this.leading,
    this.leadingGap = AppSpacing.md2,
    this.onTap,
  });

  final String id;
  final String name;
  final MealNutrition nutrition;
  final DietSettings settings;
  final String? memo;
  final Color backgroundColor;
  final BorderRadius? borderRadius;
  final BoxBorder? border;
  final Widget? leading;
  final double leadingGap;
  final VoidCallback? onTap;

  /// 일일 목표치 대비 각 영양소 점유율의 상대 비율을 계산
  /// (목표가 0이거나 점유율 합이 0인데 영양소 값이 존재하면 칼로리 기여도 비율로 폴백)
  static ({double carbs, double protein, double fat}) computeMacroBarRatios({
    required MealNutrition nutrition,
    required DietSettings settings,
  }) {
    double safePos(double v) => v.isFinite && v > 0 ? v : 0.0;
    final carbs = safePos(nutrition.carbs);
    final protein = safePos(nutrition.protein);
    final fat = safePos(nutrition.fat);

    final cMax = settings.rangeFor(NutrientType.carbs).max;
    final pMax = settings.rangeFor(NutrientType.protein).max;
    final fMax = settings.rangeFor(NutrientType.fat).max;

    final cShare = cMax > 0 ? carbs / cMax : 0.0;
    final pShare = pMax > 0 ? protein / pMax : 0.0;
    final fShare = fMax > 0 ? fat / fMax : 0.0;
    final total = cShare + pShare + fShare;
    if (total > 0 && total.isFinite) {
      return (
        carbs: cShare / total,
        protein: pShare / total,
        fat: fShare / total,
      );
    }

    final cKcal = carbs * 4.0;
    final pKcal = protein * 4.0;
    final fKcal = fat * 9.0;
    final kcalTotal = cKcal + pKcal + fKcal;
    if (kcalTotal > 0 && kcalTotal.isFinite) {
      return (
        carbs: cKcal / kcalTotal,
        protein: pKcal / kcalTotal,
        fat: fKcal / kcalTotal,
      );
    }
    return (carbs: 0.0, protein: 0.0, fat: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final effectiveRadius =
        borderRadius ?? BorderRadius.circular(AppSpacing.bentoOuterRadius);
    final memoText = memo?.trim() ?? '';
    final ratios = computeMacroBarRatios(
      nutrition: nutrition,
      settings: settings,
    );
    final trackColor = backgroundColor == AppColors.surfaceElevated
        ? AppColors.surfaceSubtle
        : AppColors.surfaceElevated;

    final card = AnimatedContainer(
      duration: AppMotion.fast,
      curve: AppMotion.standardCurve,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 4,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: effectiveRadius,
      ),
      foregroundDecoration: border != null
          ? BoxDecoration(
              borderRadius: effectiveRadius,
              border: border,
            )
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (leading != null) ...[
                leading!,
                if (leadingGap > 0) SizedBox(width: leadingGap),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      style: AppTypography.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (memoText.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        memoText,
                        key: Key('meal_card_memo_$id'),
                        style: AppTypography.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md2),
              Row(
                key: Key('meal_calories_$id'),
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${nutrition.calories.round()}',
                    style: AppTypography.metricMedium.copyWith(
                      fontSize: 18,
                      height: 1.1,
                      color: AppColors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    'kcal',
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          MealMacroBar(
            key: Key('meal_macro_bar_$id'),
            carbsRatio: ratios.carbs,
            proteinRatio: ratios.protein,
            fatRatio: ratios.fat,
            trackColor: trackColor,
          ),
        ],
      ),
    );

    if (onTap == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: card,
    );
  }
}

/// 탄단지 상대 비율을 깔끔한 가로 분할 pill 바로 표시하는 위젯
class MealMacroBar extends StatelessWidget {
  const MealMacroBar({
    super.key,
    required this.carbsRatio,
    required this.proteinRatio,
    required this.fatRatio,
    required this.trackColor,
    this.height = 4.5,
  });

  final double carbsRatio;
  final double proteinRatio;
  final double fatRatio;
  final Color trackColor;
  final double height;

  static const double _segmentGap = 3.0;

  List<(double ratio, Color color)> _filterVisibleSegments(
    List<(double ratio, Color color)> segments,
    double maxWidth,
  ) {
    if (segments.length <= 1) return segments;

    final visible = List<(double ratio, Color color)>.from(segments);
    while (visible.length > 1) {
      final totalRatio =
          visible.fold<double>(0.0, (sum, seg) => sum + seg.$1);
      if (totalRatio <= 0) break;

      final usableWidth = maxWidth.isFinite
          ? math.max(0.0, maxWidth - _segmentGap * (visible.length - 1))
          : double.infinity;

      final pruned = visible.where((seg) {
        final share = seg.$1 / totalRatio;
        if (!usableWidth.isFinite) {
          return share >= 0.02;
        }
        return usableWidth * share >= height;
      }).toList();

      if (pruned.length == visible.length) break;
      if (pruned.isEmpty) {
        final dominant = visible.reduce((a, b) => a.$1 >= b.$1 ? a : b);
        return [dominant];
      }
      visible
        ..clear()
        ..addAll(pruned);
    }
    return visible;
  }

  @override
  Widget build(BuildContext context) {
    final segments = <(double ratio, Color color)>[
      if (carbsRatio > 0) (carbsRatio, AppColors.colorForNutrient(NutrientType.carbs)),
      if (proteinRatio > 0) (proteinRatio, AppColors.colorForNutrient(NutrientType.protein)),
      if (fatRatio > 0) (fatRatio, AppColors.colorForNutrient(NutrientType.fat)),
    ];
    final radius = BorderRadius.circular(height / 2);

    if (segments.isEmpty) {
      return SizedBox(
        height: height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: radius,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final visible = _filterVisibleSegments(segments, constraints.maxWidth);
        return SizedBox(
          height: height,
          child: Row(
            children: [
              for (var i = 0; i < visible.length; i++) ...[
                if (i > 0) const SizedBox(width: _segmentGap),
                Expanded(
                  flex: (visible[i].$1 * 1000).round().clamp(1, 1000),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: visible[i].$2,
                      borderRadius: radius,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// 스와이프 시 뒤쪽 영역에 적용할 배경·안쪽 테두리 스타일
class MealSwipeBackingStyle {
  const MealSwipeBackingStyle({
    required this.backgroundColor,
    required this.borderColor,
    required this.reachedBorderColor,
  });

  final Color backgroundColor;
  final Color borderColor;
  final Color reachedBorderColor;

  static const MealSwipeBackingStyle neutralAdd = MealSwipeBackingStyle(
    backgroundColor: AppColors.surfaceElevated,
    borderColor: Color(0x3DF5F5F5),
    reachedBorderColor: Color(0x73F5F5F5),
  );

  static const MealSwipeBackingStyle dangerDelete = MealSwipeBackingStyle(
    backgroundColor: AppColors.dangerSoft,
    borderColor: Color(0x59EF4444),
    reachedBorderColor: Color(0xA6EF4444),
  );
}

/// 메인 식단 목록과 즐겨찾기 타일이 공유하는 공용 스와이프 래퍼
/// - 뒤쪽 영역에 카드 안쪽으로 정렬된 border(바깥 돌출 방지)
/// - 스와이프 진행도에 비례해 앞쪽 카드 투명화
/// - 임계점 통과 시 햅틱 피드백
class MealSwipeActionCard extends StatefulWidget {
  const MealSwipeActionCard({
    super.key,
    required this.dismissibleKey,
    this.backingKey,
    this.opacityKey,
    required this.borderRadius,
    required this.direction,
    this.dismissThresholds = const <DismissDirection, double>{},
    this.background,
    this.secondaryBackground,
    this.startToEndStyle,
    this.endToStartStyle,
    this.confirmDismiss,
    this.onDismissed,
    required this.child,
  });

  final Key dismissibleKey;
  final Key? backingKey;
  final Key? opacityKey;
  final BorderRadius borderRadius;
  final DismissDirection direction;
  final Map<DismissDirection, double> dismissThresholds;
  final Widget? background;
  final Widget? secondaryBackground;
  final MealSwipeBackingStyle? startToEndStyle;
  final MealSwipeBackingStyle? endToStartStyle;
  final ConfirmDismissCallback? confirmDismiss;
  final DismissDirectionCallback? onDismissed;
  final Widget child;

  @override
  State<MealSwipeActionCard> createState() => _MealSwipeActionCardState();
}

class _MealSwipeActionCardState extends State<MealSwipeActionCard> {
  final ValueNotifier<double> _swipeProgress = ValueNotifier<double>(0.0);
  DismissDirection? _activeDirection;
  bool _isThresholdReached = false;

  @override
  void dispose() {
    _swipeProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MealSwipeBackingStyle? style;
    switch (_activeDirection) {
      case DismissDirection.startToEnd:
        style = widget.startToEndStyle;
      case DismissDirection.endToStart:
        style = widget.endToStartStyle;
      default:
        style = null;
    }

    final backingColor = style?.backgroundColor ?? Colors.transparent;
    final backingBorder = style != null
        ? Border.all(
            color: _isThresholdReached
                ? style.reachedBorderColor
                : style.borderColor,
            width: 1.0,
            strokeAlign: BorderSide.strokeAlignInside,
          )
        : null;

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: DecoratedBox(
        key: widget.backingKey,
        decoration: BoxDecoration(
          color: backingColor,
          borderRadius: widget.borderRadius,
          border: backingBorder,
        ),
        child: Dismissible(
          key: widget.dismissibleKey,
          direction: widget.direction,
          dismissThresholds: widget.dismissThresholds,
          onUpdate: (details) {
            _swipeProgress.value = details.progress.clamp(0.0, 1.0);
            if (details.reached && !details.previousReached) {
              HapticFeedback.mediumImpact();
            }
            final nextDirection =
                details.progress > 0 ? details.direction : null;
            final nextReached = details.progress > 0 && details.reached;
            if (nextDirection != _activeDirection ||
                nextReached != _isThresholdReached) {
              setState(() {
                _activeDirection = nextDirection;
                _isThresholdReached = nextReached;
              });
            }
          },
          background: widget.background,
          secondaryBackground: widget.secondaryBackground,
          confirmDismiss: widget.confirmDismiss,
          onDismissed: widget.onDismissed,
          child: ValueListenableBuilder<double>(
            valueListenable: _swipeProgress,
            child: widget.child,
            builder: (_, progress, child) => Opacity(
              key: widget.opacityKey,
              opacity: (1.0 - progress).clamp(0.0, 1.0),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// 식단 추가 시 부드럽게 커지며 나타나는 개별 식사 카드 (입장 애니메이션 + 좌우 스와이프)
class AnimatedMealEntryCard extends StatefulWidget {
  const AnimatedMealEntryCard({
    super.key,
    required this.entry,
    required this.settings,
    this.animateEntrance = false,
    this.borderRadius,
    this.onEntranceCompleted,
    this.onTap,
    this.onAddToDiet,
    this.onDelete,
  });

  final MealEntry entry;
  final DietSettings settings;
  final bool animateEntrance;
  final BorderRadius? borderRadius;
  final VoidCallback? onEntranceCompleted;
  final VoidCallback? onTap;
  final FutureOr<void> Function()? onAddToDiet;
  final VoidCallback? onDelete;

  @override
  State<AnimatedMealEntryCard> createState() => _AnimatedMealEntryCardState();
}

class _AnimatedMealEntryCardState extends State<AnimatedMealEntryCard>
    with SingleTickerProviderStateMixin {
  late final bool _useEntranceWrapper;
  AnimationController? _controller;
  Animation<double>? _curve;
  Animation<double>? _scale;

  @override
  void initState() {
    super.initState();
    _useEntranceWrapper = widget.animateEntrance;
    if (_useEntranceWrapper) {
      final controller = AnimationController(
        vsync: this,
        duration: AppMotion.page,
        value: 0.0,
      );
      final curve = CurvedAnimation(
        parent: controller,
        curve: AppMotion.standardCurve,
      );
      _controller = controller;
      _curve = curve;
      _scale = Tween<double>(begin: 0.92, end: 1.0).animate(curve);
      controller.forward().whenComplete(() {
        if (mounted) {
          widget.onEntranceCompleted?.call();
        }
      });
    }
  }

  @override
  void dispose() {
    (_curve as CurvedAnimation?)?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final effectiveRadius =
        widget.borderRadius ?? BorderRadius.circular(AppSpacing.bentoOuterRadius);

    final Widget tappableCard = MealBlockCard(
      id: e.id,
      name: e.name,
      nutrition: e.nutrition,
      settings: widget.settings,
      memo: e.memo,
      backgroundColor: AppColors.surface,
      borderRadius: effectiveRadius,
      onTap: widget.onTap,
    );

    Widget content = tappableCard;
    if (widget.onAddToDiet != null || widget.onDelete != null) {
      final DismissDirection direction;
      if (widget.onAddToDiet != null && widget.onDelete != null) {
        direction = DismissDirection.horizontal;
      } else if (widget.onAddToDiet != null) {
        direction = DismissDirection.startToEnd;
      } else {
        direction = DismissDirection.endToStart;
      }

      content = MealSwipeActionCard(
        dismissibleKey: Key('meal_dismissible_${e.id}'),
        backingKey: Key('meal_swipe_backing_${e.id}'),
        opacityKey: Key('meal_swipe_opacity_${e.id}'),
        borderRadius: effectiveRadius,
        direction: direction,
        dismissThresholds: const {
          DismissDirection.startToEnd: 0.25,
          DismissDirection.endToStart: 0.35,
        },
        startToEndStyle: MealSwipeBackingStyle.neutralAdd,
        endToStartStyle: MealSwipeBackingStyle.dangerDelete,
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 20),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.add_rounded,
                size: 20,
                color: AppColors.textPrimary,
              ),
              const SizedBox(width: AppSpacing.xs2),
              Text(
                '식단에 추가',
                style: AppTypography.label.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '삭제',
                style: AppTypography.label.copyWith(
                  color: AppColors.danger,
                ),
              ),
              const SizedBox(width: AppSpacing.xs2),
              const TrashIcon(
                size: 18,
                color: AppColors.danger,
              ),
            ],
          ),
        ),
        confirmDismiss: (dir) async {
          if (dir == DismissDirection.startToEnd) {
            await widget.onAddToDiet?.call();
            return false;
          }
          return widget.onDelete != null;
        },
        onDismissed: (dir) {
          if (dir == DismissDirection.endToStart) {
            widget.onDelete?.call();
          }
        },
        child: tappableCard,
      );
    }

    // 입장 애니메이션으로 마운트된 카드는 트리 구조를 유지해 Dismissible 리마운트를 방지
    if (!_useEntranceWrapper) {
      return content;
    }

    return SizeTransition(
      sizeFactor: _curve!,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: _curve!,
        child: ScaleTransition(
          scale: _scale!,
          child: content,
        ),
      ),
    );
  }
}
