import 'package:material_ui/material_ui.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// 준비 중인 탭이나 기능을 깔끔하게 표시하는 공통 컴포넌트
class ComingSoonView extends StatelessWidget {
  const ComingSoonView({
    super.key,
    this.icon,
    this.iconWidget,
    required this.title,
    this.subtitle = 'Coming Soon',
  }) : assert(icon != null || iconWidget != null);

  final IconData? icon;
  final Widget? iconWidget;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              ),
              alignment: Alignment.center,
              child: iconWidget ??
                  Icon(
                    icon,
                    size: 26,
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(title, style: AppTypography.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(subtitle, style: AppTypography.bodyMuted),
          ],
        ),
      ),
    );
  }
}
