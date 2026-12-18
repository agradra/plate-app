import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../models/diet_settings.dart';
import '../../../models/favorite_folder.dart';
import '../../../models/favorite_meal.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../meal_entry_card.dart';

/// 드래그 중 손가락을 따라다니는 고스트 카드
class FavoriteDragGhost extends StatelessWidget {
  const FavoriteDragGhost({
    super.key,
    required this.stackKey,
    required this.dragCurrentGlobal,
    required this.settings,
    required this.folderAnchor,
    required this.folderItemCount,
    required this.mealAnchor,
    required this.draggingCount,
  });

  final GlobalKey stackKey;
  final Offset dragCurrentGlobal;
  final DietSettings settings;
  final FavoriteFolder? folderAnchor;
  final int folderItemCount;
  final FavoriteMeal? mealAnchor;
  final int draggingCount;

  @override
  Widget build(BuildContext context) {
    final stackBox = stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || !stackBox.hasSize) {
      return const SizedBox.shrink();
    }
    final local = stackBox.globalToLocal(dragCurrentGlobal);

    final folder = folderAnchor;
    if (folder != null) {
      final maxTop = math.max(0.0, stackBox.size.height - 56.0);
      return Positioned(
        key: const Key('favorite_drag_ghost'),
        left: AppSpacing.md,
        right: AppSpacing.md,
        top: (local.dy - 28).clamp(0.0, maxTop).toDouble(),
        child: IgnorePointer(
          child: Transform.scale(
            scale: 1.03,
            child: Opacity(
              opacity: 0.94,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AppSpacing.bentoOuterRadius),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.scrim.withValues(alpha: 0.55),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.folder_rounded,
                        size: 20,
                        color: AppColors.textPrimary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          folder.name,
                          style: AppTypography.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '$folderItemCount개',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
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

    final anchor = mealAnchor;
    if (anchor == null) return const SizedBox.shrink();
    final extraCount = math.max(0, draggingCount - 1);
    final maxTop = math.max(0.0, stackBox.size.height - 72.0);

    return Positioned(
      key: const Key('favorite_drag_ghost'),
      left: AppSpacing.md,
      right: AppSpacing.md,
      top: (local.dy - 36).clamp(0.0, maxTop).toDouble(),
      child: IgnorePointer(
        child: Transform.scale(
          scale: 1.03,
          child: Opacity(
            opacity: 0.94,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSpacing.bentoOuterRadius),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.scrim.withValues(alpha: 0.55),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  MealBlockCard(
                    id: 'ghost_${anchor.id}',
                    name: anchor.name,
                    nutrition: anchor.nutrition,
                    settings: settings,
                    memo: anchor.memo,
                    backgroundColor: AppColors.surfaceSubtle,
                  ),
                  if (extraCount > 0)
                    Positioned(
                      right: 12,
                      top: -8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusFull),
                        ),
                        child: Text(
                          '+$extraCount',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.textOnAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 드래그 재정렬 시 뒤에 있는 항목들이 비켜주며 생기는 실시간 드롭 슬롯
class FavoriteDropSlot extends StatelessWidget {
  const FavoriteDropSlot({
    super.key,
    required this.isActive,
    required this.height,
    required this.borderRadius,
  });

  final bool isActive;
  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.fast,
      curve: AppMotion.standardCurve,
      height: isActive ? height + AppSpacing.bentoGap : 0.0,
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(),
      child: isActive
          ? Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.bentoGap),
              child: Container(
                key: const Key('favorite_drag_placeholder'),
                height: height,
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.45),
                  borderRadius: borderRadius,
                  border: Border.all(
                    color: AppColors.borderStrong,
                    width: 1,
                  ),
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}
