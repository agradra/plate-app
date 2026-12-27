import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../models/meal_draft.dart';
import '../../models/meal_nutrition.dart';
import '../../models/nutrient_type.dart';
import '../../services/app_logger.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_toast.dart';
import '../common/plate_ui_primitives.dart';
import 'nutrient_form_grid.dart';

export '../../models/meal_draft.dart' show MealDraft;

/// 식단 직접 입력 팝업 본문 (활성화된 영양소만 표시 + 탄단지 입력 시 칼로리 자동 계산)
class DirectMealEntryPopup extends StatefulWidget {
  const DirectMealEntryPopup({
    super.key,
    required this.settings,
    required this.onSubmit,
    required this.onClose,
    this.initialValue,
    this.submitLabel = '저장하기',
    this.onBeforeSubmit,
  });

  final DietSettings settings;
  final Future<void> Function(MealDraft draft) onSubmit;
  final VoidCallback onClose;
  final MealDraft? initialValue;
  final String submitLabel;
  final bool Function(MealDraft draft)? onBeforeSubmit;

  @override
  State<DirectMealEntryPopup> createState() => _DirectMealEntryPopupState();
}

class _DirectMealEntryPopupState extends State<DirectMealEntryPopup> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _caloriesController = TextEditingController();
  final TextEditingController _memoController = TextEditingController();
  late final Map<NutrientType, TextEditingController> _nutrientControllers;

  bool _caloriesManuallyEdited = false;
  bool _isSaving = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _nutrientControllers = {
      for (final type in NutrientType.values) type: TextEditingController(),
    };

    final initial = widget.initialValue;
    if (initial != null) {
      final nutrition = initial.nutrition;
      _nameController.text = initial.name;
      _caloriesController.text = nutrition.calories.round().toString();
      _memoController.text = initial.memo ?? '';

      for (final type in NutrientType.values) {
        final value = nutrition.valueFor(type);
        if (value > 0) {
          _nutrientControllers[type]?.text =
              NutrientFormatter.formatNumber(value);
        }
      }

      final macroCalories = MealNutrition.computeMacroCalories(
        carbs: nutrition.carbs,
        protein: nutrition.protein,
        fat: nutrition.fat,
      );
      _caloriesManuallyEdited =
          macroCalories.round() != nutrition.calories.round();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _caloriesController.dispose();
    _memoController.dispose();
    for (final controller in _nutrientControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  double _readNutrient(NutrientType type) {
    final raw = _nutrientControllers[type]?.text.trim() ?? '';
    return double.tryParse(raw) ?? 0.0;
  }

  String _computedMacroCaloriesHint() {
    final computed = MealNutrition.computeMacroCalories(
      carbs: _readNutrient(NutrientType.carbs),
      protein: _readNutrient(NutrientType.protein),
      fat: _readNutrient(NutrientType.fat),
    ).round();
    return computed > 0 ? '$computed' : '0';
  }

  void _recalculateCaloriesIfNeeded() {
    if (_caloriesManuallyEdited) return;

    final computed = MealNutrition.computeMacroCalories(
      carbs: _readNutrient(NutrientType.carbs),
      protein: _readNutrient(NutrientType.protein),
      fat: _readNutrient(NutrientType.fat),
    ).round();

    _caloriesController.text = computed > 0 ? '$computed' : '';
  }

  Future<void> _handleSubmit() async {
    if (_isSaving) return;

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() {
        _nameError = '음식 이름을 입력해 주세요.';
      });
      return;
    }

    setState(() {
      _nameError = null;
      _isSaving = true;
    });

    try {
      final carbs = _readNutrient(NutrientType.carbs);
      final protein = _readNutrient(NutrientType.protein);
      final fat = _readNutrient(NutrientType.fat);
      final rawCalories = double.tryParse(_caloriesController.text.trim());
      final calories = rawCalories ??
          MealNutrition.computeMacroCalories(
            carbs: carbs,
            protein: protein,
            fat: fat,
          );

      final draft = MealDraft(
        name: name,
        nutrition: MealNutrition(
          calories: calories,
          carbs: carbs,
          sugar: _readNutrient(NutrientType.sugar),
          protein: protein,
          fat: fat,
          saturatedFat: _readNutrient(NutrientType.saturatedFat),
          transFat: _readNutrient(NutrientType.transFat),
          sodium: _readNutrient(NutrientType.sodium),
          cholesterol: _readNutrient(NutrientType.cholesterol),
        ).sanitized(),
        memo: MealNutrition.sanitizeOptionalMemo(_memoController.text),
      );

      if (widget.onBeforeSubmit != null && !widget.onBeforeSubmit!(draft)) {
        return;
      }

      await widget.onSubmit(draft);
      if (!mounted) return;
      widget.onClose();
    } catch (e) {
      AppLogger.error('식단 저장 실패: $e');
      if (mounted) {
        PlateToast.error('저장에 실패했습니다');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  static const EdgeInsets _fieldScrollPadding =
      EdgeInsets.fromLTRB(20, 44, 20, 108);

  @override
  Widget build(BuildContext context) {
    final enabledNutrients = widget.settings.enabledNutrientList;

    final stack = Stack(
      fit: StackFit.expand,
      children: [
          // 1. 뒤쪽 전체 높이 스크롤 폼
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              92.0 + AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. 음식 이름
                const Text('음식 이름', style: AppTypography.label),
                const SizedBox(height: AppSpacing.xs2),
                TextField(
                  key: const Key('meal_name_input'),
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  scrollPadding: _fieldScrollPadding,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(MealNutrition.maxNameLength),
                  ],
                  style: AppTypography.body,
                  onChanged: (_) {
                    if (_nameError != null) {
                      setState(() => _nameError = null);
                    }
                  },
                  decoration: plateInputDecoration(
                    hintText: '예: 닭가슴살 도시락',
                    errorText: _nameError,
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // 2. 칼로리 (탄단지 입력 시 자동 계산, 직접 수정 가능)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('칼로리', style: AppTypography.label),
                    if (!_caloriesManuallyEdited)
                      Text(
                        '자동 계산',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs2),
                TextField(
                  key: const Key('meal_calories_input'),
                  controller: _caloriesController,
                  keyboardType: TextInputType.number,
                  scrollPadding: _fieldScrollPadding,
                  inputFormatters: [
                    BoundedDecimalTextInputFormatter.calories,
                  ],
                  style: AppTypography.metricMedium,
                  onChanged: (value) {
                    final trimmed = value.trim();
                    if (trimmed.isEmpty) {
                      if (_caloriesManuallyEdited) {
                        setState(() => _caloriesManuallyEdited = false);
                      }
                    } else if (!_caloriesManuallyEdited) {
                      setState(() => _caloriesManuallyEdited = true);
                    }
                  },
                  decoration: plateInputDecoration(
                    hintText: _computedMacroCaloriesHint(),
                    suffixText: 'kcal',
                  ),
                ),

                // 3. 활성화된 영양소만 2열 그리드로 표시
                if (enabledNutrients.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  const Text('영양 성분', style: AppTypography.label),
                  const SizedBox(height: AppSpacing.sm),
                  NutrientFormGrid(
                    nutrients: enabledNutrients,
                    controllers: _nutrientControllers,
                    keyPrefix: 'meal_nutrient_',
                    hintText: '0',
                    singleColumn: widget.settings.nutrientDisplayMode ==
                        NutrientDisplayMode.simple,
                    scrollPadding: _fieldScrollPadding,
                    onChanged: (type, _) {
                      if (type.hasCalories) {
                        _recalculateCaloriesIfNeeded();
                      }
                    },
                  ),
                ],

                const SizedBox(height: AppSpacing.md),

                // 4. 메모 (선택)
                const Text('메모 (선택)', style: AppTypography.label),
                const SizedBox(height: AppSpacing.xs2),
                TextField(
                  key: const Key('meal_memo_input'),
                  controller: _memoController,
                  maxLines: 2,
                  scrollPadding: _fieldScrollPadding,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(MealNutrition.maxMemoLength),
                  ],
                  style: AppTypography.body,
                  decoration: plateInputDecoration(
                    hintText: '간단한 메모를 남길 수 있어요',
                  ),
                ),
              ],
            ),
          ),

          // 2. 상단 페이드 마스크
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: PlateEdgeFadeMask(
              key: Key('direct_entry_top_fade'),
              color: AppColors.surface,
              height: 24,
              fromTop: true,
            ),
          ),

          // 3. 하단 페이드 마스크 + 저장 버튼
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Positioned.fill(
                  child: PlateEdgeFadeMask(
                    key: const Key('direct_entry_bottom_fade'),
                    color: AppColors.surface,
                    fromTop: true,
                    colors: [
                      AppColors.surface.withValues(alpha: 0.0),
                      AppColors.surface.withValues(alpha: 0.72),
                      AppColors.surface,
                    ],
                    stops: const [0.0, 0.35, 0.85],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    28 + AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  child: PlatePrimaryButton(
                    key: const Key('meal_submit_btn'),
                    label: widget.submitLabel,
                    isLoading: _isSaving,
                    onTap: _handleSubmit,
                  ),
                ),
              ],
            ),
          ),
        ],
    );

    return Builder(
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: stack,
      ),
    );
  }
}
