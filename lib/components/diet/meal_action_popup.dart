import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../models/meal_entry.dart';
import '../../models/meal_nutrition.dart';
import '../../services/app_logger.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/icons/bookmark_icon.dart';
import '../common/icons/pencil_icon.dart';
import '../common/icons/trash_icon.dart';
import '../common/plate_toast.dart';

/// 식단 카드 탭 시 표시되는 영양정보 표 및 4가지 빠른 작업 팝업 (편집 · 삭제 · 즐겨찾기 추가 · 식단에 추가)
class MealActionPopup extends StatefulWidget {
  const MealActionPopup({
    super.key,
    required this.entry,
    required this.settings,
    required this.onEdit,
    required this.onDelete,
    required this.onAddToFavorites,
    required this.onAddToDiet,
  });

  final MealEntry entry;
  final DietSettings settings;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final Future<void> Function() onAddToFavorites;
  final Future<void> Function() onAddToDiet;

  @override
  State<MealActionPopup> createState() => _MealActionPopupState();
}

class _MealActionPopupState extends State<MealActionPopup> {
  static const Radius _outerR = Radius.circular(AppSpacing.bentoOuterRadius);
  static const Radius _innerR = Radius.circular(AppSpacing.bentoInnerRadius);
  static const double _gap = AppSpacing.bentoGap;

  bool _isActionBusy = false;

  Future<void> _runAsyncAction(Future<void> Function() action) async {
    if (_isActionBusy) return;
    setState(() => _isActionBusy = true);
    try {
      await action();
    } catch (e) {
      AppLogger.error('식단 빠른 작업 실패: $e');
      if (mounted) {
        PlateToast.error('작업을 처리하지 못했습니다');
      }
    } finally {
      if (mounted) {
        setState(() => _isActionBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final nutrition = entry.nutrition;
    final enabledNutrients = widget.settings.enabledNutrientList;
    final isSimpleMode =
        widget.settings.nutrientDisplayMode == NutrientDisplayMode.simple;
    final memoText = entry.memo?.trim() ?? '';

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        overscroll: false,
        physics: const ClampingScrollPhysics(),
      ),
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.md,
        ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: const Key('meal_action_nutrition_table'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: const BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.only(
                topLeft: _outerR,
                topRight: _outerR,
                bottomLeft: _innerR,
                bottomRight: _innerR,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${entry.calories.round()} kcal',
                      style: AppTypography.label.copyWith(
                        fontSize: 16,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      NutrientFormatter.formatTimeHm(entry.loggedAt),
                      key: const Key('meal_action_time'),
                      style: AppTypography.caption.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                if (memoText.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    memoText,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (enabledNutrients.isNotEmpty) ...[
                  const Divider(height: 16, color: AppColors.border),
                  if (isSimpleMode)
                    for (var i = 0; i < enabledNutrients.length; i++) ...[
                      if (i > 0) const SizedBox(height: AppSpacing.xs2),
                      _NutritionTableCell(
                        label: enabledNutrients[i].label,
                        value: NutrientFormatter.formatWithUnit(
                          enabledNutrients[i],
                          nutrition.valueFor(enabledNutrients[i]),
                        ),
                      ),
                    ]
                  else
                    for (var i = 0; i < enabledNutrients.length; i += 2) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.xs2),
                    Row(
                      children: [
                        Expanded(
                          child: _NutritionTableCell(
                            label: enabledNutrients[i].label,
                            value: NutrientFormatter.formatWithUnit(
                              enabledNutrients[i],
                              nutrition.valueFor(enabledNutrients[i]),
                            ),
                          ),
                        ),
                        // 홀수 행에서도 구분선 폭(21px)을 동일하게 유지해 좌측 열 정렬 일치
                        Container(
                          width: 1,
                          height: 14,
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          color: i + 1 < enabledNutrients.length
                              ? AppColors.border
                              : Colors.transparent,
                        ),
                        Expanded(
                          child: i + 1 < enabledNutrients.length
                              ? _NutritionTableCell(
                                  label: enabledNutrients[i + 1].label,
                                  value: NutrientFormatter.formatWithUnit(
                                    enabledNutrients[i + 1],
                                    nutrition.valueFor(enabledNutrients[i + 1]),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: _gap),
          SizedBox(
            height: 68,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ActionTile(
                    key: const Key('meal_action_edit'),
                    label: '편집',
                    icon: const PencilIcon(
                      size: 19,
                      isAnimated: false,
                      color: AppColors.textPrimary,
                    ),
                    backgroundColor: AppColors.surfaceElevated,
                    textColor: AppColors.textPrimary,
                    borderRadius: const BorderRadius.all(_innerR),
                    onTap: _isActionBusy ? null : widget.onEdit,
                  ),
                ),
                const SizedBox(width: _gap),
                Expanded(
                  child: _ActionTile(
                    key: const Key('meal_action_delete'),
                    label: '삭제',
                    icon: const TrashIcon(
                      size: 19,
                      color: AppColors.danger,
                    ),
                    backgroundColor: AppColors.dangerSoft,
                    textColor: AppColors.danger,
                    borderRadius: const BorderRadius.all(_innerR),
                    onTap: _isActionBusy ? null : widget.onDelete,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: _gap),
          SizedBox(
            height: 68,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ActionTile(
                    key: const Key('meal_action_favorite'),
                    label: '즐겨찾기 추가',
                    icon: const BookmarkIcon(
                      size: 19,
                      isAnimated: false,
                      color: AppColors.textPrimary,
                    ),
                    backgroundColor: AppColors.surfaceElevated,
                    textColor: AppColors.textPrimary,
                    borderRadius: const BorderRadius.only(
                      topLeft: _innerR,
                      topRight: _innerR,
                      bottomLeft: _outerR,
                      bottomRight: _innerR,
                    ),
                    onTap: _isActionBusy
                        ? null
                        : () => _runAsyncAction(widget.onAddToFavorites),
                  ),
                ),
                const SizedBox(width: _gap),
                Expanded(
                  child: _ActionTile(
                    key: const Key('meal_action_add_diet'),
                    label: '식단에 추가',
                    icon: const Icon(
                      Icons.add_rounded,
                      size: 22,
                      color: AppColors.textPrimary,
                    ),
                    backgroundColor: AppColors.surfaceElevated,
                    textColor: AppColors.textPrimary,
                    borderRadius: const BorderRadius.only(
                      topLeft: _innerR,
                      topRight: _innerR,
                      bottomLeft: _innerR,
                      bottomRight: _outerR,
                    ),
                    onTap: _isActionBusy
                        ? null
                        : () => _runAsyncAction(widget.onAddToDiet),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _NutritionTableCell extends StatelessWidget {
  const _NutritionTableCell({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.caption,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: AppSpacing.xs2),
        Text(
          value,
          style: AppTypography.caption.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    super.key,
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.textColor,
    required this.borderRadius,
    required this.onTap,
  });

  final String label;
  final Widget icon;
  final Color backgroundColor;
  final Color textColor;
  final BorderRadius borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: borderRadius,
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: AppSpacing.xs2),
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
