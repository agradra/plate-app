import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/ai_meal_models.dart';
import '../../models/meal_nutrition.dart';
import '../../models/nutrient_type.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_ui_primitives.dart';
import 'nutrient_form_grid.dart';

/// AI 분석 결과(다중 음식 탭 + 영양소 편집 폼) 뷰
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
    this.singleColumn = false,
    this.bottomPadding = AppSpacing.md,
    required this.onSelectTab,
    required this.onRemoveTab,
    required this.onFieldChanged,
  });

  final List<AiMealDraft> foods;
  final int selectedIndex;
  final List<NutrientType> enabledNutrients;
  final TextEditingController nameController;
  final TextEditingController caloriesController;
  final TextEditingController memoController;
  final Map<NutrientType, TextEditingController> nutrientControllers;
  final bool singleColumn;
  final double bottomPadding;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<int> onRemoveTab;
  final VoidCallback onFieldChanged;

  @override
  Widget build(BuildContext context) {
    final fieldScrollPadding = EdgeInsets.fromLTRB(
      20,
      64,
      20,
      bottomPadding + 16,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. 뒤쪽 전체 높이 스크롤 폼 (상단 탭 및 하단 입력 그리드 뒤로 자연스럽게 지나감)
        SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            36 + AppSpacing.sm + 4,
            AppSpacing.md,
            bottomPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('음식 이름', style: AppTypography.caption),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                key: const Key('ai_field_name'),
                controller: nameController,
                scrollPadding: fieldScrollPadding,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(MealNutrition.maxNameLength),
                ],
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
                keyboardType: TextInputType.number,
                scrollPadding: fieldScrollPadding,
                inputFormatters: [
                  BoundedDecimalTextInputFormatter.calories,
                ],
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
                  scrollPadding: fieldScrollPadding,
                  onChanged: (_, _) => onFieldChanged(),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              const Text('메모 (선택)', style: AppTypography.caption),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                key: const Key('ai_field_memo'),
                controller: memoController,
                scrollPadding: fieldScrollPadding,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(MealNutrition.maxMemoLength),
                ],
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
            ],
          ),
        ),

        // 2. 상단 페이드 마스크 (음식 탭 영역 아래로 스크롤되는 내용이 서서히 사라짐)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: PlateEdgeFadeMask(
            key: const Key('ai_food_editor_top_fade'),
            color: AppColors.surface,
            height: 36 + 22,
            fromTop: true,
            colors: [
              AppColors.surface,
              AppColors.surface.withValues(alpha: 0.82),
              AppColors.surface.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.55, 1.0],
          ),
        ),

        // 3. 상단 음식별 탭 캡슐 스트립
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SizedBox(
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md2,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusFull,
                      ),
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
        ),
      ],
    );
  }
}
