import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../../common/icons/folder_plus_corner_icon.dart';

/// 즐겨찾기 팝업 하단 액션 바
/// - 일반 루트 화면: 폴더 추가 아이콘 버튼 + '새 즐겨찾기 추가' 버튼
/// - 폴더 내부: 폴더 추가 버튼이 부드럽게 축소·퇴장
/// - 선택 모드: '새 즐겨찾기 추가' 버튼이 '여기로 이동' / '취소'로 이등분
class FavoriteBottomActionBar extends StatelessWidget {
  const FavoriteBottomActionBar({
    super.key,
    required this.isSelectionMode,
    required this.inFolder,
    required this.hasSelectedItems,
    required this.folderIconController,
    required this.onAddFolder,
    required this.onAddNewFavorite,
    required this.onMoveSelectedHere,
    required this.onCancelSelection,
  });

  final bool isSelectionMode;
  final bool inFolder;
  final bool hasSelectedItems;
  final FolderPlusCornerIconController folderIconController;
  final VoidCallback onAddFolder;
  final VoidCallback onAddNewFavorite;
  final VoidCallback onMoveSelectedHere;
  final VoidCallback onCancelSelection;

  @override
  Widget build(BuildContext context) {
    final showFolderBtn = !isSelectionMode && !inFolder;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: showFolderBtn ? 1.0 : 0.0),
            duration: AppMotion.page,
            curve: AppMotion.standardCurve,
            builder: (context, v, child) {
              if (v <= 0.01) return const SizedBox.shrink();
              return SizedBox(
                width: math.max(
                  0.0,
                  (AppSpacing.buttonHeightLg + AppSpacing.sm) * v,
                ),
                height: AppSpacing.buttonHeightLg,
                child: ClipRect(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Opacity(
                      opacity: v.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.75 + 0.25 * v,
                        child: IgnorePointer(
                          ignoring: v < 0.5,
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
            child: Semantics(
              button: true,
              label: '폴더 추가',
              child: GestureDetector(
                key: const Key('favorite_add_folder_btn'),
                behavior: HitTestBehavior.opaque,
                onTap: onAddFolder,
                child: Container(
                  width: AppSpacing.buttonHeightLg,
                  height: AppSpacing.buttonHeightLg,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.radiusFull,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: FolderPlusCornerIcon(
                    size: 20,
                    color: AppColors.textPrimary,
                    controller: folderIconController,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalWidth = constraints.maxWidth;
                const gap = AppSpacing.sm;
                return TweenAnimationBuilder<double>(
                  tween: Tween(end: isSelectionMode ? 1.0 : 0.0),
                  duration: AppMotion.normal,
                  curve: AppMotion.standardCurve,
                  builder: (context, s, _) {
                    final leftWidth = math.max(
                      0.0,
                      totalWidth * (1.0 - 0.5 * s) - (gap * 0.5 * s),
                    );
                    final rightWidth = math.max(
                      0.0,
                      ((totalWidth - gap) * 0.5) * s,
                    );

                    return Row(
                      children: [
                        SizedBox(
                          width: leftWidth,
                          height: AppSpacing.buttonHeightLg,
                          child: GestureDetector(
                            key: isSelectionMode
                                ? const Key('favorite_move_here_btn')
                                : const Key('favorite_add_new_btn'),
                            behavior: HitTestBehavior.opaque,
                            onTap: isSelectionMode
                                ? (hasSelectedItems ? onMoveSelectedHere : null)
                                : onAddNewFavorite,
                            child: AnimatedContainer(
                              duration: AppMotion.fast,
                              curve: AppMotion.standardCurve,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelectionMode && !hasSelectedItems
                                    ? AppColors.surfaceElevated
                                    : AppColors.primary,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusFull,
                                ),
                              ),
                              child: ClipRect(
                                child: AnimatedSwitcher(
                                  duration: AppMotion.fast,
                                  switchInCurve: AppMotion.standardCurve,
                                  switchOutCurve: AppMotion.standardCurve,
                                  child: Text(
                                    isSelectionMode ? '여기로 이동' : '새 즐겨찾기 추가',
                                    key: ValueKey(isSelectionMode),
                                    maxLines: 1,
                                    overflow: TextOverflow.fade,
                                    softWrap: false,
                                    style: AppTypography.label.copyWith(
                                      color:
                                          isSelectionMode && !hasSelectedItems
                                              ? AppColors.textMuted
                                              : AppColors.textOnAccent,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (s > 0.01) ...[
                          SizedBox(width: gap * s),
                          SizedBox(
                            width: rightWidth,
                            height: AppSpacing.buttonHeightLg,
                            child: ClipRect(
                              child: Opacity(
                                opacity: s.clamp(0.0, 1.0),
                                child: GestureDetector(
                                  key: const Key('favorite_selection_cancel_btn'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: onCancelSelection,
                                  child: Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(
                                        AppSpacing.radiusFull,
                                      ),
                                    ),
                                    child: Text(
                                      '취소',
                                      maxLines: 1,
                                      softWrap: false,
                                      style: AppTypography.label.copyWith(
                                        color: AppColors.textPrimary,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
