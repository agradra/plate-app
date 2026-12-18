import 'package:material_ui/material_ui.dart';

import '../../models/ai_meal_models.dart';
import '../../models/nutrient_type.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_ui_primitives.dart';
import 'nutrient_form_grid.dart';

/// AI 분석 결과(다중 음식 탭 + 영양소 편집 폼 + 일괄 저장 버튼) 뷰
class AiFoodEditorForm extends StatelessWidget {
  const AiFoodEditorForm({
    super.key,
    required this.foods,
    required this.selectedIndex,
    required this.enabledNutrients,
    required this.nameController,
    required this.caloriesController,
    required this.memoController,
    required this.nutrientControllers,
    required this.isSaving,
    this.singleColumn = false,
    required this.onSelectTab,
    required this.onRemoveTab,
    required this.onFieldChanged,
    required this.onSaveAll,
  });

  final List<AiMealDraft> foods;
  final int selectedIndex;
  final List<NutrientType> enabledNutrients;
  final TextEditingController nameController;
  final TextEditingController caloriesController;
  final TextEditingController memoController;
  final Map<NutrientType, TextEditingController> nutrientControllers;
  final bool isSaving;
  final bool singleColumn;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<int> onRemoveTab;
  final VoidCallback onFieldChanged;
  final VoidCallback onSaveAll;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // 음식별 탭 스트립
        SizedBox(
          height: 36,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            scrollDirection: Axis.horizontal,
            itemCount: foods.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs2),
            itemBuilder: (context, index) {
              final food = foods[index];
              final isSelected = index == selectedIndex;
              final label = food.name.isEmpty ? '음식 ${index + 1}' : food.name;

              return GestureDetector(
                key: Key('ai_food_tab_$index'),
                onTap: () => onSelectTab(index),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md2),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: AppTypography.caption.copyWith(
                          color: isSelected
                              ? AppColors.textOnAccent
                              : AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs2),
                      GestureDetector(
                        key: Key('ai_food_remove_$index'),
                        onTap: () => onRemoveTab(index),
                        child: Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: isSelected
                              ? AppColors.textOnAccent
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: AppSpacing.sm),

        // 현재 선택된 음식의 편집 가능한 입력 폼
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('음식 이름', style: AppTypography.caption),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  key: const Key('ai_field_name'),
                  controller: nameController,
                  style: AppTypography.body,
                  onChanged: (_) => onFieldChanged(),
                  decoration: plateInputDecoration(
                    hintText: '음식 이름',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md2,
                      vertical: 10,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text('칼로리', style: AppTypography.caption),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  key: const Key('ai_field_calories'),
                  controller: caloriesController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [positiveDecimalFormatter],
                  style: AppTypography.body,
                  onChanged: (_) => onFieldChanged(),
                  decoration: plateInputDecoration(
                    hintText: '-',
                    suffixText: 'kcal',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md2,
                      vertical: 10,
                    ),
                  ),
                ),
                if (enabledNutrients.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  NutrientFormGrid(
                    nutrients: enabledNutrients,
                    controllers: nutrientControllers,
                    keyPrefix: 'ai_field_',
                    hintText: '-',
                    singleColumn: singleColumn,
                    onChanged: (_, _) => onFieldChanged(),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                const Text('메모 (선택)', style: AppTypography.caption),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  key: const Key('ai_field_memo'),
                  controller: memoController,
                  style: AppTypography.body,
                  onChanged: (_) => onFieldChanged(),
                  decoration: plateInputDecoration(
                    hintText: '간단한 메모',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md2,
                      vertical: 10,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                PlatePrimaryButton(
                  key: const Key('ai_save_all_btn'),
                  height: 46,
                  isLoading: isSaving,
                  label: foods.length > 1 ? '${foods.length}개 식단 저장하기' : '저장하기',
                  onTap: onSaveAll,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
