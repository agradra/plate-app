import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../state/diet_settings_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/input_formatters.dart';
import '../common/plate_ui_primitives.dart';

/// 설정 탭의 목표 칼로리 최소/최대 범위 입력 카드 (칼로리 우선 기준)
class TargetCaloriesCard extends StatefulWidget {
  const TargetCaloriesCard({
    super.key,
    required this.controller,
    this.embeddedInPopup = false,
  });

  final DietSettingsController controller;
  final bool embeddedInPopup;

  @override
  State<TargetCaloriesCard> createState() => _TargetCaloriesCardState();
}

class _TargetCaloriesCardState extends State<TargetCaloriesCard> {
  late final TextEditingController _minController;
  late final TextEditingController _maxController;
  final FocusNode _minFocus = FocusNode();
  final FocusNode _maxFocus = FocusNode();
  bool _minDirty = false;
  bool _maxDirty = false;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _minController = TextEditingController(text: '${s.minCalories}');
    _maxController = TextEditingController(text: '${s.maxCalories}');
    _minFocus.addListener(_handleMinFocusChange);
    _maxFocus.addListener(_handleMaxFocusChange);
    widget.controller.addListener(_syncFromController);
  }

  @override
  void didUpdateWidget(covariant TargetCaloriesCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncFromController);
      widget.controller.addListener(_syncFromController);
      _syncFromController(force: true);
    }
  }

  void _setControllerText(TextEditingController ctrl, String next) {
    if (ctrl.text == next) return;
    ctrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  void _handleMinFocusChange() {
    if (!_minFocus.hasFocus) {
      if (_minDirty) {
        _minDirty = false;
        _commitMin(_minController.text);
      }
      _syncFromController();
    }
  }

  void _handleMaxFocusChange() {
    if (!_maxFocus.hasFocus) {
      if (_maxDirty) {
        _maxDirty = false;
        _commitMax(_maxController.text);
      }
      _syncFromController();
    }
  }

  void _syncFromController({bool force = false}) {
    final s = widget.controller.settings;
    if (force || !_minFocus.hasFocus || !_minDirty) {
      _setControllerText(_minController, '${s.minCalories}');
      if (force || !_minFocus.hasFocus) _minDirty = false;
    }
    if (force || !_maxFocus.hasFocus || !_maxDirty) {
      _setControllerText(_maxController, '${s.maxCalories}');
      if (force || !_maxFocus.hasFocus) _maxDirty = false;
    }
  }

  void _commitPendingEdits() {
    if (_minDirty) {
      _minDirty = false;
      _commitMin(_minController.text);
    }
    if (_maxDirty) {
      _maxDirty = false;
      _commitMax(_maxController.text);
    }
  }

  void _commitMin(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null) return;
    widget.controller.setCalorieRange(min: parsed);
  }

  void _commitMax(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null) return;
    widget.controller.setCalorieRange(max: parsed);
  }

  void _stepMinBy(int delta) {
    _commitPendingEdits();
    final s = widget.controller.settings;
    final nextMin = (s.minCalories + delta).clamp(0, s.maxCalories);
    widget.controller.setCalorieRange(min: nextMin);
    _syncFromController(force: true);
  }

  void _stepMaxBy(int delta) {
    _commitPendingEdits();
    final s = widget.controller.settings;
    final nextMax = s.maxCalories + delta;
    widget.controller.setCalorieRange(max: nextMax);
    _syncFromController(force: true);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromController);
    _minFocus.removeListener(_handleMinFocusChange);
    _maxFocus.removeListener(_handleMaxFocusChange);
    _minController.dispose();
    _maxController.dispose();
    _minFocus.dispose();
    _maxFocus.dispose();
    super.dispose();
  }

  Widget _buildStepBlock({
    required String label,
    required bool isLeft,
    required bool canPlus,
    required bool canMinus,
    required double maxInputValue,
    required Key plusKey,
    required Key minusKey,
    required Key inputKey,
    required TextEditingController controller,
    required FocusNode focusNode,
    required VoidCallback onPlus,
    required VoidCallback onMinus,
    required VoidCallback onChanged,
    required ValueChanged<String> onSubmitted,
  }) {
    final outerRadius = isLeft
        ? const BorderRadius.horizontal(
            left: Radius.circular(AppSpacing.bentoOuterRadius),
            right: Radius.circular(AppSpacing.bentoInnerRadius),
          )
        : const BorderRadius.horizontal(
            left: Radius.circular(AppSpacing.bentoInnerRadius),
            right: Radius.circular(AppSpacing.bentoOuterRadius),
          );
    final plusRadius = BorderRadius.only(
      topLeft: Radius.circular(isLeft ? 14 : 8),
      topRight: Radius.circular(isLeft ? 8 : 14),
      bottomLeft: const Radius.circular(6),
      bottomRight: const Radius.circular(6),
    );
    final minusRadius = BorderRadius.only(
      topLeft: const Radius.circular(6),
      topRight: const Radius.circular(6),
      bottomLeft: Radius.circular(isLeft ? 14 : 8),
      bottomRight: Radius.circular(isLeft ? 8 : 14),
    );

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.45),
        borderRadius: outerRadius,
      ),
      child: Column(
        children: [
          _CalorieStepButton(
            key: plusKey,
            label: '+100',
            enabled: canPlus,
            borderRadius: plusRadius,
            onTap: onPlus,
          ),
          const SizedBox(height: AppSpacing.xs2),
          TextField(
            key: inputKey,
            controller: controller,
            focusNode: focusNode,
            keyboardType: TextInputType.number,
            inputFormatters: [
              BoundedDecimalTextInputFormatter(
                maxValue: maxInputValue,
                maxDecimalPlaces: 0,
              ),
            ],
            textAlign: TextAlign.center,
            style: AppTypography.metricMedium.copyWith(fontSize: 18),
            onChanged: (_) => onChanged(),
            onSubmitted: onSubmitted,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs2,
                vertical: 12,
              ),
              labelText: label,
              labelStyle: AppTypography.caption,
              suffixText: 'kcal',
              suffixStyle: AppTypography.caption.copyWith(fontSize: 10),
              filled: true,
              fillColor: AppColors.surfaceSubtle,
              border: OutlineInputBorder(
                borderRadius:
                    BorderRadius.circular(AppSpacing.bentoInnerRadius),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs2),
          _CalorieStepButton(
            key: minusKey,
            label: '-100',
            enabled: canMinus,
            borderRadius: minusRadius,
            onTap: onMinus,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final s = widget.controller.settings;
        final canMinPlus = s.minCalories < s.maxCalories;
        final canMinMinus = s.minCalories > 0;
        final canMaxPlus = s.maxCalories < DietSettings.maxCaloriesLimit;
        final canMaxMinus = s.maxCalories > DietSettings.minCaloriesLimit;

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!widget.embeddedInPopup) ...[
              const Text('목표 칼로리 범위', style: AppTypography.titleMedium),
              const SizedBox(height: AppSpacing.xs),
            ],
            const Text(
              '하루 목표 칼로리의 최소·최대 범위를 설정합니다. 변경 시 영양소 목표 한도도 비율에 맞게 자동 조정됩니다.',
              style: AppTypography.caption,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _buildStepBlock(
                    label: '최소',
                    isLeft: true,
                    canPlus: canMinPlus,
                    canMinus: canMinMinus,
                    maxInputValue: s.maxCalories.toDouble(),
                    plusKey: const Key('calories_min_plus_100'),
                    minusKey: const Key('calories_min_minus_100'),
                    inputKey: const Key('target_calories_min_input'),
                    controller: _minController,
                    focusNode: _minFocus,
                    onPlus: () => _stepMinBy(100),
                    onMinus: () => _stepMinBy(-100),
                    onChanged: () => _minDirty = true,
                    onSubmitted: (raw) {
                      _minDirty = false;
                      _commitMin(raw);
                      _syncFromController(force: true);
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.bentoGap),
                Expanded(
                  child: _buildStepBlock(
                    label: '최대',
                    isLeft: false,
                    canPlus: canMaxPlus,
                    canMinus: canMaxMinus,
                    maxInputValue: DietSettings.maxCaloriesLimit.toDouble(),
                    plusKey: const Key('calories_plus_100'),
                    minusKey: const Key('calories_minus_100'),
                    inputKey: const Key('target_calories_max_input'),
                    controller: _maxController,
                    focusNode: _maxFocus,
                    onPlus: () => _stepMaxBy(100),
                    onMinus: () => _stepMaxBy(-100),
                    onChanged: () => _maxDirty = true,
                    onSubmitted: (raw) {
                      _maxDirty = false;
                      _commitMax(raw);
                      _syncFromController(force: true);
                    },
                  ),
                ),
              ],
            ),
          ],
        );
        if (widget.embeddedInPopup) return content;
        return PlateSectionCard(child: content);
      },
    );
  }
}

class _CalorieStepButton extends StatelessWidget {
  const _CalorieStepButton({
    super.key,
    required this.label,
    required this.enabled,
    required this.borderRadius,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final BorderRadius borderRadius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.normal,
        curve: AppMotion.standardCurve,
        width: double.infinity,
        height: 36,
        decoration: BoxDecoration(
          color: enabled
              ? AppColors.surfaceElevated
              : AppColors.surfaceElevated.withValues(alpha: 0.35),
          borderRadius: borderRadius,
        ),
        alignment: Alignment.center,
        child: AnimatedDefaultTextStyle(
          duration: AppMotion.normal,
          curve: AppMotion.standardCurve,
          style: AppTypography.label.copyWith(
            fontSize: 12.5,
            color: enabled
                ? AppColors.textPrimary
                : AppColors.textMuted.withValues(alpha: 0.45),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}
