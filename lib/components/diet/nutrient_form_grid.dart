import 'package:material_ui/material_ui.dart';

import '../../models/nutrient_type.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/input_formatters.dart';
import '../common/plate_ui_primitives.dart';

export '../../utils/input_formatters.dart' show BoundedDecimalTextInputFormatter;

/// 활성화된 영양소들을 2열 그리드(간단 모드 시 1열 전체 폭) 입력 폼으로 렌더링하는 공용 위젯
class NutrientFormGrid extends StatelessWidget {
  const NutrientFormGrid({
    super.key,
    required this.nutrients,
    required this.controllers,
    required this.keyPrefix,
    this.hintText = '0',
    this.singleColumn = false,
    this.scrollPadding = const EdgeInsets.all(20.0),
    this.onChanged,
  });

  final List<NutrientType> nutrients;
  final Map<NutrientType, TextEditingController> controllers;
  final String keyPrefix;
  final String hintText;
  final bool singleColumn;
  final EdgeInsets scrollPadding;
  final void Function(NutrientType type, String value)? onChanged;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    if (singleColumn) {
      for (var i = 0; i < nutrients.length; i++) {
        rows.add(_buildField(nutrients[i]));
        if (i + 1 < nutrients.length) {
          rows.add(const SizedBox(height: AppSpacing.sm));
        }
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      );
    }

    for (var i = 0; i < nutrients.length; i += 2) {
      final left = nutrients[i];
      final right = i + 1 < nutrients.length ? nutrients[i + 1] : null;

      rows.add(
        Row(
          children: [
            Expanded(child: _buildField(left)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: right != null ? _buildField(right) : const SizedBox.shrink(),
            ),
          ],
        ),
      );

      if (i + 2 < nutrients.length) {
        rows.add(const SizedBox(height: AppSpacing.sm));
      }
    }

    return Column(children: rows);
  }

  Widget _buildField(NutrientType type) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(type.label, style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        TextField(
          key: Key('$keyPrefix${type.name}'),
          controller: controllers[type],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          scrollPadding: scrollPadding,
          inputFormatters: [
            BoundedDecimalTextInputFormatter.forNutrient(type),
          ],
          style: AppTypography.body,
          onChanged:
              onChanged != null ? (value) => onChanged!(type, value) : null,
          decoration: plateInputDecoration(
            hintText: hintText,
            suffixText: type.unit,
          ),
        ),
      ],
    );
  }
}
