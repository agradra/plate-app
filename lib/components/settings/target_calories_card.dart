import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/diet_settings_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_ui_primitives.dart';

/// 설정 탭의 목표 칼로리 입력 카드 (포커스/블러 동기화 및 -100/+100 스텝 지원)
class TargetCaloriesCard extends StatefulWidget {
  const TargetCaloriesCard({
    super.key,
    required this.controller,
  });

  final DietSettingsController controller;

  @override
  State<TargetCaloriesCard> createState() => _TargetCaloriesCardState();
}

class _TargetCaloriesCardState extends State<TargetCaloriesCard> {
  late final TextEditingController _textController;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(
      text: '${widget.controller.settings.targetCalories}',
    );
    _focusNode.addListener(_handleFocusChange);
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

  void _handleFocusChange() {
    if (!_focusNode.hasFocus) {
      _syncFromController(force: true);
    }
  }

  void _syncFromController({bool force = false}) {
    if (!force && _focusNode.hasFocus) return;
    final nextText = '${widget.controller.settings.targetCalories}';
    if (_textController.text != nextText) {
      _textController.text = nextText;
    }
  }

  void _applyFromText(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null) return;
    widget.controller.setTargetCalories(parsed);
  }

  void _stepBy(int delta) {
    final next = widget.controller.settings.targetCalories + delta;
    widget.controller.setTargetCalories(next);
    // 포커스 중 스텝 버튼을 눌러도 즉시 입력창 숫자가 반영되도록 강제 동기화
    _syncFromController(force: true);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromController);
    _focusNode.removeListener(_handleFocusChange);
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PlateSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('목표 칼로리', style: AppTypography.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            '하루 기준 칼로리를 정하면 탄·단·지가 자동으로 계산됩니다',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _CalorieStepButton(
                key: const Key('calories_minus_100'),
                label: '-100',
                onTap: () => _stepBy(-100),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextField(
                  key: const Key('target_calories_input'),
                  controller: _textController,
                  focusNode: _focusNode,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.center,
                  style: AppTypography.metricMedium,
                  onChanged: _applyFromText,
                  onSubmitted: (raw) {
                    _applyFromText(raw);
                    _syncFromController(force: true);
                  },
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 10,
                    ),
                    suffixText: 'kcal',
                    suffixStyle: AppTypography.caption,
                    filled: true,
                    fillColor: AppColors.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _CalorieStepButton(
                key: const Key('calories_plus_100'),
                label: '+100',
                onTap: () => _stepBy(100),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalorieStepButton extends StatelessWidget {
  const _CalorieStepButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: AppSpacing.buttonHeightSm,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        alignment: Alignment.center,
        child: Text(label, style: AppTypography.label),
      ),
    );
  }
}
