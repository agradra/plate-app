import 'package:material_ui/material_ui.dart';

import '../../../models/favorite_folder.dart';
import '../../../models/favorite_meal.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../../common/icons/bookmark_off_icon.dart';
import '../../common/plate_ui_primitives.dart';
import 'favorite_drag_overlay.dart';

/// 즐겨찾기 루트 목록 섹션 (폴더 + 루트 즐겨찾기)
class FavoriteRootSection extends StatelessWidget {
  const FavoriteRootSection({
    super.key,
    required this.folders,
    required this.rootFavorites,
    required this.isDraggingFolder,
    required this.isDraggingMeal,
    required this.draggingIds,
    required this.draggingFolderId,
    required this.hoveredFolderId,
    required this.dropTargetIndex,
    required this.folderDropTargetIndex,
    required this.draggedItemHeight,
    this.bottomPadding = AppSpacing.md,
    required this.buildFolderTile,
    required this.buildMealTile,
  });

  final List<FavoriteFolder> folders;
  final List<FavoriteMeal> rootFavorites;
  final bool isDraggingFolder;
  final bool isDraggingMeal;
  final Set<String> draggingIds;
  final String? draggingFolderId;
  final String? hoveredFolderId;
  final int? dropTargetIndex;
  final int? folderDropTargetIndex;
  final double draggedItemHeight;
  final double bottomPadding;
  final Widget Function(FavoriteFolder folder, BorderRadius borderRadius)
      buildFolderTile;
  final Widget Function(FavoriteMeal meal, BorderRadius borderRadius)
      buildMealTile;

  @override
  Widget build(BuildContext context) {
    if (folders.isEmpty && rootFavorites.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(bottom: bottomPadding),
        child: const PlateEmptyState(
          key: Key('favorite_empty_state'),
          icon: BookmarkOffIcon(
            size: 40,
            strokeWidth: 1.75,
            color: AppColors.borderStrong,
          ),
          message: '저장된 즐겨찾기가 없습니다',
        ),
      );
    }

    final remainingFolderIndexById = <String, int>{};
    var fCursor = 0;
    for (final f in folders) {
      if (!isDraggingFolder || f.id != draggingFolderId) {
        remainingFolderIndexById[f.id] = fCursor++;
      }
    }

    final remainingMealIndexById = <String, int>{};
    var mCursor = 0;
    for (final m in rootFavorites) {
      if (!isDraggingMeal || !draggingIds.contains(m.id)) {
        remainingMealIndexById[m.id] = mCursor++;
      }
    }

    final totalCount = folders.length + rootFavorites.length;
    return Stack(
      fit: StackFit.expand,
      children: [
        ListView.builder(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            bottomPadding,
          ),
          itemCount: totalCount,
          itemBuilder: (context, index) {
            final radius = AppSpacing.bentoListRadius(index, totalCount);
            if (index < folders.length) {
              final folder = folders[index];
              final isDraggedOut =
                  isDraggingFolder && folder.id == draggingFolderId;
              final slot = _resolveDragSlotVisibility(
                enabled: isDraggingFolder,
                remainingIndex: remainingFolderIndexById[folder.id],
                remainingCount: fCursor,
                dropTargetIndex: folderDropTargetIndex,
                isLastItem: index == folders.length - 1,
              );

              return _ReorderableBentoSlot(
                isDraggedOut: isDraggedOut,
                hasBottomGap: index < totalCount - 1,
                showSlotBefore: slot.before,
                showSlotAfter: slot.after,
                slotHeight: draggedItemHeight,
                borderRadius: radius,
                child: buildFolderTile(folder, radius),
              );
            }

            final mealIndex = index - folders.length;
            final fav = rootFavorites[mealIndex];
            final isDraggedOut =
                isDraggingMeal && draggingIds.contains(fav.id);
            final slot = _resolveDragSlotVisibility(
              enabled: isDraggingMeal && hoveredFolderId == null,
              remainingIndex: remainingMealIndexById[fav.id],
              remainingCount: mCursor,
              dropTargetIndex: dropTargetIndex,
              isLastItem: mealIndex == rootFavorites.length - 1,
            );

            return _ReorderableBentoSlot(
              isDraggedOut: isDraggedOut,
              hasBottomGap: index < totalCount - 1,
              showSlotBefore: slot.before,
              showSlotAfter: slot.after,
              slotHeight: draggedItemHeight,
              borderRadius: radius,
              child: buildMealTile(fav, radius),
            );
          },
        ),
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: PlateEdgeFadeMask(
            key: Key('favorite_root_top_fade'),
            color: AppColors.surface,
            height: 24,
            fromTop: true,
          ),
        ),
      ],
    );
  }
}

/// 즐겨찾기 폴더 내부 섹션 (상단 폴더 복귀 헤더 + 폴더 내 즐겨찾기 목록)
class FavoriteFolderSection extends StatelessWidget {
  const FavoriteFolderSection({
    super.key,
    required this.folderHeaderKey,
    required this.folder,
    required this.items,
    required this.isDraggingMealInFolder,
    required this.isHoveringFolderOut,
    required this.draggingIds,
    required this.dropTargetIndex,
    required this.draggedItemHeight,
    this.bottomPadding = AppSpacing.md,
    required this.onCloseFolder,
    required this.buildMealTile,
  });

  final GlobalKey folderHeaderKey;
  final FavoriteFolder folder;
  final List<FavoriteMeal> items;
  final bool isDraggingMealInFolder;
  final bool isHoveringFolderOut;
  final Set<String> draggingIds;
  final int? dropTargetIndex;
  final double draggedItemHeight;
  final double bottomPadding;
  final VoidCallback onCloseFolder;
  final Widget Function(FavoriteMeal meal, BorderRadius borderRadius)
      buildMealTile;

  @override
  Widget build(BuildContext context) {
    final remainingIndexById = <String, int>{};
    var mCursor = 0;
    for (final m in items) {
      if (!isDraggingMealInFolder || !draggingIds.contains(m.id)) {
        remainingIndexById[m.id] = mCursor++;
      }
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (items.isEmpty && !isDraggingMealInFolder)
          Padding(
            padding: EdgeInsets.fromLTRB(0, 56, 0, bottomPadding),
            child: const PlateEmptyState(
              key: Key('favorite_folder_empty_state'),
              icon: BookmarkOffIcon(
                size: 40,
                strokeWidth: 1.75,
                color: AppColors.borderStrong,
              ),
              message: '폴더에 저장된 즐겨찾기가 없습니다',
            ),
          )
        else
          ListView.builder(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              56 + AppSpacing.xs,
              AppSpacing.md,
              bottomPadding,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final fav = items[index];
              final radius = AppSpacing.bentoListRadius(index, items.length);
              final isDraggedOut =
                  isDraggingMealInFolder && draggingIds.contains(fav.id);
              final slot = _resolveDragSlotVisibility(
                enabled: isDraggingMealInFolder && !isHoveringFolderOut,
                remainingIndex: remainingIndexById[fav.id],
                remainingCount: mCursor,
                dropTargetIndex: dropTargetIndex,
                isLastItem: index == items.length - 1,
              );

              return _ReorderableBentoSlot(
                isDraggedOut: isDraggedOut,
                hasBottomGap: index < items.length - 1,
                showSlotBefore: slot.before,
                showSlotAfter: slot.after,
                slotHeight: draggedItemHeight,
                borderRadius: radius,
                child: buildMealTile(fav, radius),
              );
            },
          ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: PlateEdgeFadeMask(
            key: const Key('favorite_folder_top_fade'),
            color: AppColors.surface,
            height: 56 + 18,
            fromTop: true,
            colors: [
              AppColors.surface,
              AppColors.surface.withValues(alpha: 0.84),
              AppColors.surface.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.62, 1.0],
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: GestureDetector(
              key: const Key('favorite_folder_back_btn'),
              behavior: HitTestBehavior.opaque,
              onTap: onCloseFolder,
              child: AnimatedContainer(
                key: folderHeaderKey,
                duration: AppMotion.fast,
                curve: AppMotion.standardCurve,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md2,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isHoveringFolderOut
                      ? AppColors.surfaceSubtle
                      : AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: isHoveringFolderOut
                      ? Border.all(color: AppColors.primary, width: 1.5)
                      : null,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.chevron_left_rounded,
                      size: 20,
                      color: AppColors.textPrimary,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Icon(
                      Icons.folder_rounded,
                      size: 16,
                      color: folder.color.color,
                    ),
                    const SizedBox(width: AppSpacing.xs2),
                    Expanded(
                      child: Text(
                        folder.name,
                        style: AppTypography.label,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      isHoveringFolderOut ? '바깥으로 이동' : '${items.length}개',
                      style: AppTypography.caption.copyWith(
                        color: isHoveringFolderOut
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                        fontWeight: isHoveringFolderOut
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReorderableBentoSlot extends StatelessWidget {
  const _ReorderableBentoSlot({
    required this.isDraggedOut,
    required this.hasBottomGap,
    required this.showSlotBefore,
    required this.showSlotAfter,
    required this.slotHeight,
    required this.borderRadius,
    required this.child,
  });

  final bool isDraggedOut;
  final bool hasBottomGap;
  final bool showSlotBefore;
  final bool showSlotAfter;
  final double slotHeight;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FavoriteDropSlot(
          isActive: showSlotBefore,
          height: slotHeight,
          borderRadius: borderRadius,
        ),
        Offstage(
          offstage: isDraggedOut,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: !isDraggedOut && hasBottomGap ? AppSpacing.bentoGap : 0,
            ),
            child: child,
          ),
        ),
        FavoriteDropSlot(
          isActive: showSlotAfter,
          height: slotHeight,
          borderRadius: borderRadius,
        ),
      ],
    );
  }
}

({bool before, bool after}) _resolveDragSlotVisibility({
  required bool enabled,
  required int? remainingIndex,
  required int remainingCount,
  required int? dropTargetIndex,
  required bool isLastItem,
}) {
  if (!enabled) return (before: false, after: false);
  final isLastRemaining =
      remainingIndex != null && remainingIndex == remainingCount - 1;
  final showBefore =
      remainingIndex != null && dropTargetIndex == remainingIndex;
  final showAfter = (isLastRemaining && dropTargetIndex == remainingCount) ||
      (remainingCount == 0 && isLastItem);
  return (before: showBefore, after: showAfter);
}
