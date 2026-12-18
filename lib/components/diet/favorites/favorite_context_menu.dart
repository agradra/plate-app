import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../../common/icons/pencil_icon.dart';
import '../../common/icons/trash_icon.dart';

enum FavoriteLongPressAction { select, edit, delete }

/// 즐겨찾기 항목 또는 폴더를 꾹 눌렀을 때 누른 위치에 표시되는 인라인 드롭다운 메뉴
List<Widget> buildFavoriteContextMenuOverlay({
  required GlobalKey stackKey,
  required Offset? anchorGlobal,
  required bool isLongPressHeld,
  required bool isFolderMenu,
  required bool isBatchDelete,
  required int selectedCount,
  required VoidCallback onDismiss,
  required ValueChanged<FavoriteLongPressAction> onFolderAction,
  required ValueChanged<FavoriteLongPressAction> onMealAction,
}) {
  final stackBox = stackKey.currentContext?.findRenderObject() as RenderBox?;
  if (stackBox == null || !stackBox.hasSize || anchorGlobal == null) {
    return const [];
  }

  const menuWidth = 144.0;
  final estimatedHeight =
      isBatchDelete ? 52.0 : (isFolderMenu ? 94.0 : 136.0);

  final local = stackBox.globalToLocal(anchorGlobal);
  final maxLeft =
      math.max(AppSpacing.md, stackBox.size.width - menuWidth - AppSpacing.md);
  final left = (local.dx - menuWidth * 0.5).clamp(AppSpacing.md, maxLeft);

  final fitsBelow =
      local.dy + 14 + estimatedHeight <= stackBox.size.height - AppSpacing.sm;
  final maxTop =
      math.max(AppSpacing.xs, stackBox.size.height - estimatedHeight);
  final top = (fitsBelow ? local.dy + 14.0 : local.dy - estimatedHeight - 14.0)
      .clamp(AppSpacing.xs, maxTop)
      .toDouble();

  return [
    Positioned.fill(
      key: const ValueKey('favorite_context_menu_scrim_layer'),
      child: IgnorePointer(
        ignoring: isLongPressHeld,
        child: GestureDetector(
          key: const Key('favorite_context_menu_scrim'),
          behavior: HitTestBehavior.translucent,
          onTap: onDismiss,
        ),
      ),
    ),
    Positioned(
      key: const ValueKey('favorite_context_menu_position'),
      left: left,
      top: top,
      width: menuWidth,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: AppMotion.fast,
        curve: AppMotion.standardCurve,
        builder: (context, value, child) {
          return Transform.scale(
            scale: 0.92 + 0.08 * value,
            alignment: fitsBelow ? Alignment.topCenter : Alignment.bottomCenter,
            child: Opacity(
              opacity: value,
              child: child,
            ),
          );
        },
        child: Container(
          key: const Key('favorite_context_menu'),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: AppColors.borderStrong, width: 1),
            boxShadow: [
              BoxShadow(
                color: AppColors.scrim.withValues(alpha: 0.55),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: isFolderMenu
                ? [
                    _InlineMenuActionItem(
                      key: const Key('favorite_folder_action_edit'),
                      icon: const PencilIcon(
                        size: 16,
                        isAnimated: false,
                        color: AppColors.textPrimary,
                      ),
                      label: '수정',
                      textColor: AppColors.textPrimary,
                      onTap: () => onFolderAction(FavoriteLongPressAction.edit),
                    ),
                    _InlineMenuActionItem(
                      key: const Key('favorite_folder_action_delete'),
                      icon: const TrashIcon(
                        size: 16,
                        color: AppColors.danger,
                      ),
                      label: '삭제',
                      textColor: AppColors.danger,
                      onTap: () =>
                          onFolderAction(FavoriteLongPressAction.delete),
                    ),
                  ]
                : isBatchDelete
                    ? [
                        _InlineMenuActionItem(
                          key: const Key('favorite_action_delete'),
                          icon: const TrashIcon(
                            size: 16,
                            color: AppColors.danger,
                          ),
                          label: '$selectedCount개 삭제',
                          textColor: AppColors.danger,
                          onTap: () =>
                              onMealAction(FavoriteLongPressAction.delete),
                        ),
                      ]
                    : [
                        _InlineMenuActionItem(
                          key: const Key('favorite_action_select'),
                          icon: const Icon(
                            Icons.check_box_outlined,
                            size: 16,
                            color: AppColors.textPrimary,
                          ),
                          label: '선택',
                          textColor: AppColors.textPrimary,
                          onTap: () =>
                              onMealAction(FavoriteLongPressAction.select),
                        ),
                        _InlineMenuActionItem(
                          key: const Key('favorite_action_edit'),
                          icon: const PencilIcon(
                            size: 16,
                            isAnimated: false,
                            color: AppColors.textPrimary,
                          ),
                          label: '수정',
                          textColor: AppColors.textPrimary,
                          onTap: () =>
                              onMealAction(FavoriteLongPressAction.edit),
                        ),
                        _InlineMenuActionItem(
                          key: const Key('favorite_action_delete'),
                          icon: const TrashIcon(
                            size: 16,
                            color: AppColors.danger,
                          ),
                          label: '삭제',
                          textColor: AppColors.danger,
                          onTap: () =>
                              onMealAction(FavoriteLongPressAction.delete),
                        ),
                      ],
          ),
        ),
      ),
    ),
  ];
}

class _InlineMenuActionItem extends StatelessWidget {
  const _InlineMenuActionItem({
    super.key,
    required this.icon,
    required this.label,
    required this.textColor,
    required this.onTap,
  });

  final Widget icon;
  final String label;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: Row(
          children: [
            icon,
            const SizedBox(width: AppSpacing.sm),
            Text(
              label,
              style: AppTypography.label.copyWith(color: textColor),
            ),
          ],
        ),
      ),
    );
  }
}
