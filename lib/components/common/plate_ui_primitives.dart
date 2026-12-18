import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// 설정 탭 등 섹션 카드 공용 컨테이너
class PlateSectionCard extends StatelessWidget {
  const PlateSectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: child,
    );
  }
}

/// 팝업/화면 하단 풀폭 기본 CTA 알약 버튼
class PlatePrimaryButton extends StatelessWidget {
  const PlatePrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.isLoading = false,
    this.height = AppSpacing.buttonHeightLg,
  });

  final String label;
  final VoidCallback? onTap;
  final bool isLoading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null || isLoading;
    return Semantics(
      button: true,
      enabled: !disabled,
      label: label,
      child: GestureDetector(
        onTap: disabled ? null : onTap,
        behavior: HitTestBehavior.opaque,
        child: Opacity(
          opacity: disabled ? 0.65 : 1.0,
          child: Container(
            width: double.infinity,
            height: height,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            ),
            alignment: Alignment.center,
            child: isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.textOnAccent,
                    ),
                  )
                : Text(
                    label,
                    style: AppTypography.label.copyWith(
                      fontSize: 15,
                      color: AppColors.textOnAccent,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// 목록/초기 화면 공용 빈 상태 안내 뷰
class PlateEmptyState extends StatelessWidget {
  const PlateEmptyState({
    super.key,
    required this.icon,
    required this.message,
  });

  final Widget icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: AppSpacing.md2),
            Text(
              message,
              style: AppTypography.bodyMuted.copyWith(
                color: AppColors.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// 설정 카드 공용 `-` / `+` 원형 스텝 버튼
class PlateStepButton extends StatelessWidget {
  const PlateStepButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 34,
    this.enabled = true,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final active = enabled && onTap != null;
    return Semantics(
      button: true,
      enabled: active,
      child: GestureDetector(
        onTap: active ? onTap : null,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 16,
            color: active ? AppColors.textPrimary : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

/// 식단 입력 폼 공용 TextField Decoration
InputDecoration plateInputDecoration({
  required String hintText,
  String? suffixText,
  String? errorText,
  EdgeInsetsGeometry contentPadding = const EdgeInsets.symmetric(
    horizontal: AppSpacing.md2,
    vertical: 12,
  ),
}) {
  return InputDecoration(
    isDense: true,
    hintText: hintText,
    hintStyle: AppTypography.bodyMuted,
    suffixText: suffixText,
    suffixStyle: AppTypography.caption,
    errorText: errorText,
    filled: true,
    fillColor: AppColors.surfaceElevated,
    contentPadding: contentPadding,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      borderSide: BorderSide.none,
    ),
  );
}
