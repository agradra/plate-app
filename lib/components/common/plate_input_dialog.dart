import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'plate_ui_primitives.dart';

/// 공용 단일 텍스트 입력 다이얼로그 (제목 + 닫기 + 입력필드 + 체크 확인 버튼)
Future<String?> showPlateInputDialog(
  BuildContext context, {
  required String title,
  String? hintText,
  String initialValue = '',
  int? maxLength,
  String emptyErrorText = '내용을 입력해 주세요.',
}) {
  return showDialog<String>(
    context: context,
    barrierColor: AppColors.scrim.withValues(alpha: 0.65),
    builder: (_) => PlateInputDialog(
      title: title,
      hintText: hintText,
      initialValue: initialValue,
      maxLength: maxLength,
      emptyErrorText: emptyErrorText,
    ),
  );
}

class PlateInputDialog extends StatefulWidget {
  const PlateInputDialog({
    super.key,
    required this.title,
    this.hintText,
    this.initialValue = '',
    this.maxLength,
    this.emptyErrorText = '내용을 입력해 주세요.',
  });

  final String title;
  final String? hintText;
  final String initialValue;
  final int? maxLength;
  final String emptyErrorText;

  @override
  State<PlateInputDialog> createState() => _PlateInputDialogState();
}

class _PlateInputDialogState extends State<PlateInputDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _errorText = widget.emptyErrorText);
      return;
    }
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.bentoOuterRadius),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: AppTypography.titleMedium,
                  ),
                ),
                Semantics(
                  button: true,
                  label: '닫기',
                  child: GestureDetector(
                    key: const Key('plate_input_dialog_close'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pop(),
                    child: const SizedBox(
                      width: 32,
                      height: 32,
                      child: Center(
                        child: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('plate_input_dialog_field'),
                    controller: _controller,
                    autofocus: true,
                    maxLength: widget.maxLength,
                    textInputAction: TextInputAction.done,
                    style: AppTypography.body,
                    onChanged: (_) {
                      if (_errorText != null) {
                        setState(() => _errorText = null);
                      }
                    },
                    onSubmitted: (_) => _submit(),
                    decoration: plateInputDecoration(
                      hintText: widget.hintText ?? '',
                      errorText: _errorText,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 12,
                      ),
                    ).copyWith(counterText: ''),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Semantics(
                  button: true,
                  label: '확인',
                  child: GestureDetector(
                    key: const Key('plate_input_dialog_confirm'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _submit,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.check_rounded,
                        size: 22,
                        color: AppColors.textOnAccent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
