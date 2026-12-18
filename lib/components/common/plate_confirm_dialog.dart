import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// 공용 경고/확인 다이얼로그 (취소 / 확인)
Future<bool> showPlateConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String cancelLabel = '취소',
  String confirmLabel = '확인',
  Key confirmButtonKey = const Key('plate_confirm_dialog_confirm'),
  bool isDestructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: AppColors.scrim.withValues(alpha: 0.65),
    builder: (dialogContext) {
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
              Text(title, style: AppTypography.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                message,
                style: AppTypography.bodyMuted.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: cancelLabel,
                      child: GestureDetector(
                        key: const Key('plate_confirm_dialog_cancel'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.of(dialogContext).pop(false),
                        child: Container(
                          height: AppSpacing.buttonHeightSm,
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.horizontal(
                              left: Radius.circular(AppSpacing.radiusMd),
                              right: Radius.circular(AppSpacing.bentoInnerRadius),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            cancelLabel,
                            style: AppTypography.label.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.bentoGap),
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: confirmLabel,
                      child: GestureDetector(
                        key: confirmButtonKey,
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.of(dialogContext).pop(true),
                        child: Container(
                          height: AppSpacing.buttonHeightSm,
                          decoration: BoxDecoration(
                            color: isDestructive
                                ? AppColors.dangerSoft
                                : AppColors.primary,
                            borderRadius: const BorderRadius.horizontal(
                              left: Radius.circular(AppSpacing.bentoInnerRadius),
                              right: Radius.circular(AppSpacing.radiusMd),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            confirmLabel,
                            style: AppTypography.label.copyWith(
                              color: isDestructive
                                  ? AppColors.danger
                                  : AppColors.textOnAccent,
                            ),
                          ),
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
    },
  );
  return result ?? false;
}
