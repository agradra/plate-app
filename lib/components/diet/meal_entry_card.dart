import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../models/meal_entry.dart';
import '../../models/meal_nutrition.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/icons/trash_icon.dart';

/// 메인 식단 목록과 즐겨찾기 팝업이 공유하는 공용 식단 블럭 카드
/// - 좌측: 일일 목표치 대비 점유율의 상대 비율을 나타낸 원형 탄단지 링 + 내부 칼로리
/// - 우측: 음식 이름 + 선택적 메모 (+ 선택적 우측 액션)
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
    this.trailing,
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
  final Widget? trailing;
  final VoidCallback? onTap;

  /// 일일 목표치 대비 각 영양소 점유율의 상대 비율을 계산
  static ({double carbs, double protein, double fat}) computeMacroBarRatios({
    required MealNutrition nutrition,
    required DietSettings settings,
  }) {
    final cShare = settings.targetCarbsGrams > 0
        ? math.max(0.0, nutrition.carbs) / settings.targetCarbsGrams
        : 0.0;
    final pShare = settings.targetProteinGrams > 0
        ? math.max(0.0, nutrition.protein) / settings.targetProteinGrams
        : 0.0;
    final fShare = settings.targetFatGrams > 0
        ? math.max(0.0, nutrition.fat) / settings.targetFatGrams
        : 0.0;
    final total = cShare + pShare + fShare;
    if (total <= 0) {
      return (carbs: 0.0, protein: 0.0, fat: 0.0);
    }
    return (
      carbs: cShare / total,
      protein: pShare / total,
      fat: fShare / total,
    );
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

    final cardContent = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (leading != null) ...[
          leading!,
          if (leadingGap > 0) SizedBox(width: leadingGap),
        ],
        MealMacroRing(
          key: Key('meal_macro_ring_$id'),
          calories: nutrition.calories.round(),
          carbsRatio: ratios.carbs,
          proteinRatio: ratios.protein,
          fatRatio: ratios.fat,
          trackColor: trackColor,
        ),
        const SizedBox(width: AppSpacing.md2),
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
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.xs),
          trailing!,
        ],
      ],
    );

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
      child: cardContent,
    );

    if (onTap == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: card,
    );
  }
}

/// 탄단지 상대 비율을 원형 링으로 그리고 중앙에 칼로리를 표시하는 위젯
class MealMacroRing extends StatelessWidget {
  const MealMacroRing({
    super.key,
    required this.calories,
    required this.carbsRatio,
    required this.proteinRatio,
    required this.fatRatio,
    required this.trackColor,
    this.size = 56.0,
    this.strokeWidth = 4.5,
  });

  final int calories;
  final double carbsRatio;
  final double proteinRatio;
  final double fatRatio;
  final Color trackColor;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _MealMacroRingPainter(
                carbsRatio: carbsRatio,
                proteinRatio: proteinRatio,
                fatRatio: fatRatio,
                trackColor: trackColor,
                strokeWidth: strokeWidth,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: strokeWidth + 3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$calories',
                    style: AppTypography.label.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      height: 1.05,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    'kcal',
                    style: AppTypography.caption.copyWith(
                      fontSize: 9,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MealMacroRingPainter extends CustomPainter {
  const _MealMacroRingPainter({
    required this.carbsRatio,
    required this.proteinRatio,
    required this.fatRatio,
    required this.trackColor,
    required this.strokeWidth,
  });

  final double carbsRatio;
  final double proteinRatio;
  final double fatRatio;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final segments = <(double ratio, Color color)>[
      if (carbsRatio > 0) (carbsRatio, AppColors.accentAmber),
      if (proteinRatio > 0) (proteinRatio, AppColors.accentBlue),
      if (fatRatio > 0) (fatRatio, AppColors.accentOrange),
    ];
    if (segments.isEmpty) return;

    const gapAngle = 0.08;
    final totalGap = segments.length > 1 ? gapAngle * segments.length : 0.0;
    final totalSweep = (2 * math.pi) - totalGap;
    final rect = Rect.fromCircle(center: center, radius: radius);

    var startAngle = -math.pi / 2;
    for (final (ratio, color) in segments) {
      final sweepAngle = totalSweep * ratio.clamp(0.0, 1.0);
      if (sweepAngle > 0) {
        final segPaint = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.butt;
        canvas.drawArc(rect, startAngle, sweepAngle, false, segPaint);
      }
      startAngle += sweepAngle + (segments.length > 1 ? gapAngle : 0.0);
    }
  }

  @override
  bool shouldRepaint(covariant _MealMacroRingPainter oldDelegate) {
    return oldDelegate.carbsRatio != carbsRatio ||
        oldDelegate.proteinRatio != proteinRatio ||
        oldDelegate.fatRatio != fatRatio ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth;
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
  DismissDirection? _activeSwipeDirection;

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

      final Color backingColor;
      switch (_activeSwipeDirection) {
        case DismissDirection.startToEnd:
          backingColor = AppColors.surfaceElevated;
        case DismissDirection.endToStart:
          backingColor = AppColors.dangerSoft;
        default:
          backingColor = Colors.transparent;
      }

      content = ClipRRect(
        borderRadius: effectiveRadius,
        child: ColoredBox(
          color: backingColor,
          child: Dismissible(
            key: Key('meal_dismissible_${e.id}'),
            direction: direction,
            dismissThresholds: const {
              DismissDirection.startToEnd: 0.25,
              DismissDirection.endToStart: 0.35,
            },
            onUpdate: (details) {
              final next = details.progress > 0 ? details.direction : null;
              if (next != _activeSwipeDirection) {
                setState(() => _activeSwipeDirection = next);
              }
            },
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
          ),
        ),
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
