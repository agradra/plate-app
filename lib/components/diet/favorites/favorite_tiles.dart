import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../models/diet_settings.dart';
import '../../../models/favorite_folder.dart';
import '../../../models/favorite_meal.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../../common/icons/trash_icon.dart';
import '../../common/plate_toast.dart';
import '../meal_entry_card.dart';

/// 즐겨찾기 폴더 타일
class FavoriteFolderTile extends StatelessWidget {
  const FavoriteFolderTile({
    super.key,
    required this.folderKey,
    required this.folder,
    required this.itemCount,
    required this.borderRadius,
    required this.isDropHovered,
    required this.isBeingDragged,
    required this.isLifted,
    required this.onTap,
    required this.onLongPressStart,
    required this.onLongPressMoveUpdate,
    required this.onLongPressEnd,
    required this.onLongPressCancel,
  });

  final GlobalKey folderKey;
  final FavoriteFolder folder;
  final int itemCount;
  final BorderRadius borderRadius;
  final bool isDropHovered;
  final bool isBeingDragged;
  final bool isLifted;
  final VoidCallback onTap;
  final GestureLongPressStartCallback onLongPressStart;
  final GestureLongPressMoveUpdateCallback onLongPressMoveUpdate;
  final GestureLongPressEndCallback onLongPressEnd;
  final VoidCallback onLongPressCancel;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: isBeingDragged ? 0.35 : 1.0,
      child: AnimatedScale(
        scale: isLifted ? 1.03 : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.standardCurve,
        child: GestureDetector(
          key: folderKey,
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onLongPressStart: onLongPressStart,
          onLongPressMoveUpdate: onLongPressMoveUpdate,
          onLongPressEnd: onLongPressEnd,
          onLongPressCancel: onLongPressCancel,
          child: AnimatedContainer(
            key: Key('favorite_folder_${folder.id}'),
            duration: AppMotion.fast,
            curve: AppMotion.standardCurve,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 14,
            ),
            decoration: BoxDecoration(
              color: isDropHovered
                  ? AppColors.surfaceSubtle
                  : AppColors.surfaceElevated,
              borderRadius: borderRadius,
              border: isDropHovered
                  ? Border.all(color: AppColors.primary, width: 1.5)
                  : null,
              boxShadow: isLifted
                  ? [
                      BoxShadow(
                        color: AppColors.scrim.withValues(alpha: 0.5),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : const [],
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
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '$itemCount개',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 즐겨찾기 식단 타일 (스와이프 삭제, 선택 체크박스/테두리, 꾹 누르기/드래그 지원)
class FavoriteMealTile extends StatelessWidget {
  const FavoriteMealTile({
    super.key,
    required this.itemKey,
    required this.fav,
    required this.settings,
    required this.borderRadius,
    required this.isSelectionMode,
    required this.isSelected,
    required this.isBeingDragged,
    required this.isLifted,
    required this.isDraggingAny,
    required this.isSubmitting,
    required this.swipeDirection,
    required this.onSwipeDirectionChanged,
    required this.onDismissDelete,
    required this.onTap,
    required this.onLongPressStart,
    required this.onLongPressMoveUpdate,
    required this.onLongPressEnd,
    required this.onLongPressCancel,
  });

  final GlobalKey itemKey;
  final FavoriteMeal fav;
  final DietSettings settings;
  final BorderRadius borderRadius;
  final bool isSelectionMode;
  final bool isSelected;
  final bool isBeingDragged;
  final bool isLifted;
  final bool isDraggingAny;
  final bool isSubmitting;
  final DismissDirection? swipeDirection;
  final ValueChanged<DismissDirection?> onSwipeDirectionChanged;
  final VoidCallback onDismissDelete;
  final VoidCallback onTap;
  final GestureLongPressStartCallback onLongPressStart;
  final GestureLongPressMoveUpdateCallback onLongPressMoveUpdate;
  final GestureLongPressEndCallback onLongPressEnd;
  final VoidCallback onLongPressCancel;

  @override
  Widget build(BuildContext context) {
    final backingColor =
        swipeDirection != null ? AppColors.dangerSoft : Colors.transparent;

    final Widget card = ClipRRect(
      borderRadius: borderRadius,
      child: ColoredBox(
        color: backingColor,
        child: Dismissible(
          key: Key('favorite_dismissible_${fav.id}'),
          direction: (!isSelectionMode && !isDraggingAny)
              ? DismissDirection.horizontal
              : DismissDirection.none,
          dismissThresholds: const {
            DismissDirection.startToEnd: 0.35,
            DismissDirection.endToStart: 0.35,
          },
          onUpdate: (details) {
            final next = details.progress > 0 ? details.direction : null;
            if (swipeDirection != next) {
              onSwipeDirectionChanged(next);
            }
          },
          background: const _SwipeDeleteBacking(
            alignment: Alignment.centerLeft,
          ),
          secondaryBackground: const _SwipeDeleteBacking(
            alignment: Alignment.centerRight,
          ),
          onDismissed: (_) {
            onDismissDelete();
            PlateToast.show('즐겨찾기에서 삭제했습니다');
          },
          child: MealBlockCard(
            key: Key('favorite_item_${fav.id}'),
            id: fav.id,
            name: fav.name,
            nutrition: fav.nutrition,
            settings: settings,
            memo: fav.memo,
            backgroundColor: AppColors.surfaceElevated,
            borderRadius: borderRadius,
            border: Border.all(
              color: (isSelectionMode && isSelected)
                  ? AppColors.primary
                  : Colors.transparent,
              width: 1.5,
            ),
            leadingGap: 0,
            leading: _AnimatedSelectionCheckbox(
              visible: isSelectionMode,
              checked: isSelected,
              checkboxKey: Key('favorite_checkbox_${fav.id}'),
            ),
            onTap: isSubmitting ? null : onTap,
          ),
        ),
      ),
    );

    return Opacity(
      opacity: isBeingDragged ? 0.35 : 1.0,
      child: AnimatedScale(
        scale: isLifted ? 1.03 : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.standardCurve,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.standardCurve,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            boxShadow: isLifted
                ? [
                    BoxShadow(
                      color: AppColors.scrim.withValues(alpha: 0.5),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : const [],
          ),
          child: GestureDetector(
            key: itemKey,
            onLongPressStart: onLongPressStart,
            onLongPressMoveUpdate: onLongPressMoveUpdate,
            onLongPressEnd: onLongPressEnd,
            onLongPressCancel: onLongPressCancel,
            child: card,
          ),
        ),
      ),
    );
  }
}

class _AnimatedSelectionCheckbox extends StatelessWidget {
  const _AnimatedSelectionCheckbox({
    required this.visible,
    required this.checked,
    required this.checkboxKey,
  });

  final bool visible;
  final bool checked;
  final Key checkboxKey;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: visible ? 1.0 : 0.0),
      duration: AppMotion.normal,
      curve: AppMotion.standardCurve,
      builder: (context, v, _) {
        if (v <= 0.01) return const SizedBox.shrink();
        return SizedBox(
          width: math.max(0.0, (22.0 + AppSpacing.md2) * v),
          child: ClipRect(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Opacity(
                opacity: v.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.7 + 0.3 * v,
                  child: _SelectionCheckbox(
                    key: checkboxKey,
                    checked: checked,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SelectionCheckbox extends StatelessWidget {
  const _SelectionCheckbox({
    super.key,
    required this.checked,
  });

  final bool checked;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.fast,
      curve: AppMotion.standardCurve,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: checked ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: checked ? AppColors.primary : AppColors.borderStrong,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: AnimatedOpacity(
        opacity: checked ? 1.0 : 0.0,
        duration: AppMotion.fast,
        curve: AppMotion.standardCurve,
        child: AnimatedScale(
          scale: checked ? 1.0 : 0.4,
          duration: AppMotion.fast,
          curve: AppMotion.standardCurve,
          child: const Icon(
            Icons.check_rounded,
            size: 15,
            color: AppColors.textOnAccent,
          ),
        ),
      ),
    );
  }
}

class _SwipeDeleteBacking extends StatelessWidget {
  const _SwipeDeleteBacking({required this.alignment});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final isLeft = alignment == Alignment.centerLeft;
    return Container(
      alignment: alignment,
      padding: EdgeInsets.only(left: isLeft ? 20 : 0, right: isLeft ? 0 : 20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLeft) ...[
            const TrashIcon(size: 18, color: AppColors.danger),
            const SizedBox(width: AppSpacing.xs2),
            Text(
              '삭제',
              style: AppTypography.label.copyWith(color: AppColors.danger),
            ),
          ] else ...[
            Text(
              '삭제',
              style: AppTypography.label.copyWith(color: AppColors.danger),
            ),
            const SizedBox(width: AppSpacing.xs2),
            const TrashIcon(size: 18, color: AppColors.danger),
          ],
        ],
      ),
    );
  }
}
