import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/icons/smartphone_icon.dart';
import '../common/plate_switch.dart';
import '../common/plate_ui_primitives.dart';

/// 설정 탭에서 운동 중 화면 켜짐 유지 여부를 제어하는 카드
class ScreenAwakeCard extends StatelessWidget {
  const ScreenAwakeCard({
    super.key,
    required this.isEnabled,
    required this.onChanged,
  });

  final bool isEnabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return PlateSectionCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SmartphoneIcon(
            size: 20,
            isActive: isEnabled,
            color: isEnabled ? AppColors.textPrimary : AppColors.textSecondary,
          ),
          const SizedBox(width: AppSpacing.sm),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('운동 중 화면 켜짐 유지', style: AppTypography.titleMedium),
                SizedBox(height: AppSpacing.xs),
                Text(
                  '운동 탭을 보는 동안 화면이 자동으로 꺼지지 않습니다',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          PlateSwitch(
            key: const Key('settings_keep_awake_switch'),
            value: isEnabled,
            onChanged: onChanged,
            activeThumbColor: AppColors.textOnAccent,
            activeTrackColor: AppColors.primary,
            inactiveThumbColor: AppColors.textSecondary,
            inactiveTrackColor: AppColors.surfaceElevated,
          ),
        ],
      ),
    );
  }
}
