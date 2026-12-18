import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// 단일 백분율(0~maxValue) 입력 다이얼로그
Future<int?> showPercentInputDialog(
  BuildContext context, {
  required String title,
  required int initialValue,
  required int maxValue,
}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _PercentInputDialog(
      title: title,
      initialValue: initialValue,
      maxValue: maxValue,
    ),
  );
}

/// 탄·단·지 3개 비율을 숫자로 직접 입력하는 다이얼로그
Future<({int carbs, int protein, int fat})?> showMacroNumericDialog(
  BuildContext context, {
  required int initialCarbs,
  required int initialProtein,
  required int initialFat,
}) {
  return showDialog<({int carbs, int protein, int fat})>(
    context: context,
    builder: (_) => _MacroNumericDialog(
      initialCarbs: initialCarbs,
      initialProtein: initialProtein,
      initialFat: initialFat,
    ),
  );
}

class _DialogNumberRow extends StatelessWidget {
  const _DialogNumberRow({
    required this.label,
    required this.color,
    required this.controller,
  });

  final String label;
  final Color color;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: 68,
          child: Text(label, style: AppTypography.body),
        ),
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppTypography.label,
            decoration: InputDecoration(
              isDense: true,
              suffixText: '%',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PercentInputDialog extends StatefulWidget {
  const _PercentInputDialog({
    required this.title,
    required this.initialValue,
    required this.maxValue,
  });

  final String title;
  final int initialValue;
  final int maxValue;

  @override
  State<_PercentInputDialog> createState() => _PercentInputDialogState();
}

class _PercentInputDialogState extends State<_PercentInputDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.initialValue}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      title: Text(widget.title, style: AppTypography.titleMedium),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: AppTypography.metricMedium,
        decoration: InputDecoration(
          suffixText: '%',
          hintText: '0 ~ ${widget.maxValue}',
          filled: true,
          fillColor: AppColors.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            '취소',
            style: AppTypography.label.copyWith(color: AppColors.textSecondary),
          ),
        ),
        TextButton(
          onPressed: () {
            final parsed = int.tryParse(_controller.text.trim());
            if (parsed == null) {
              Navigator.of(context).pop();
              return;
            }
            Navigator.of(context).pop(parsed.clamp(0, widget.maxValue));
          },
          child: Text(
            '적용',
            style: AppTypography.label.copyWith(color: AppColors.primary),
          ),
        ),
      ],
    );
  }
}

class _MacroNumericDialog extends StatefulWidget {
  const _MacroNumericDialog({
    required this.initialCarbs,
    required this.initialProtein,
    required this.initialFat,
  });

  final int initialCarbs;
  final int initialProtein;
  final int initialFat;

  @override
  State<_MacroNumericDialog> createState() => _MacroNumericDialogState();
}

class _MacroNumericDialogState extends State<_MacroNumericDialog> {
  late final TextEditingController _carbsCtrl;
  late final TextEditingController _proteinCtrl;
  late final TextEditingController _fatCtrl;

  @override
  void initState() {
    super.initState();
    _carbsCtrl = TextEditingController(text: '${widget.initialCarbs}');
    _proteinCtrl = TextEditingController(text: '${widget.initialProtein}');
    _fatCtrl = TextEditingController(text: '${widget.initialFat}');
  }

  @override
  void dispose() {
    _carbsCtrl.dispose();
    _proteinCtrl.dispose();
    _fatCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      title: const Text('탄·단·지 비율 직접 입력', style: AppTypography.titleMedium),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '합계가 100%가 되도록 자동 보정됩니다.',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          _DialogNumberRow(
            label: '탄수화물',
            color: AppColors.accentAmber,
            controller: _carbsCtrl,
          ),
          const SizedBox(height: AppSpacing.sm),
          _DialogNumberRow(
            label: '단백질',
            color: AppColors.accentBlue,
            controller: _proteinCtrl,
          ),
          const SizedBox(height: AppSpacing.sm),
          _DialogNumberRow(
            label: '지방',
            color: AppColors.accentOrange,
            controller: _fatCtrl,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            '취소',
            style: AppTypography.label.copyWith(color: AppColors.textSecondary),
          ),
        ),
        TextButton(
          onPressed: () {
            final c = int.tryParse(_carbsCtrl.text.trim()) ?? widget.initialCarbs;
            final p =
                int.tryParse(_proteinCtrl.text.trim()) ?? widget.initialProtein;
            final f = int.tryParse(_fatCtrl.text.trim()) ?? widget.initialFat;
            Navigator.of(context).pop((carbs: c, protein: p, fat: f));
          },
          child: Text(
            '적용',
            style: AppTypography.label.copyWith(color: AppColors.primary),
          ),
        ),
      ],
    );
  }
}
