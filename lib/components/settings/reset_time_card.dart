import 'package:material_ui/material_ui.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_ui_primitives.dart';

/// 하루 리셋 시간(기본 AM 04:00) 설정 카드
class ResetTimeCard extends StatelessWidget {
  const ResetTimeCard({
    super.key,
    required this.resetHour,
    required this.resetMinute,
    required this.onChangedHour,
  });

  final int resetHour;
  final int resetMinute;
  final ValueChanged<int> onChangedHour;

  String _formatTime(int hour, int minute) {
    final period = hour < 12 ? 'AM' : 'PM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    final h = displayHour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$period $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return PlateSectionCard(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('하루 리셋 시간', style: AppTypography.titleMedium),
                SizedBox(height: AppSpacing.xs),
                Text(
                  '매일 이 시간에 다음 날 기록으로 넘어갑니다',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PlateStepButton(
                key: const Key('reset_hour_minus'),
                icon: Icons.remove,
                onTap: () => onChangedHour((resetHour - 1 + 24) % 24),
              ),
              SizedBox(
                width: 78,
                child: Text(
                  _formatTime(resetHour, resetMinute),
                  key: const Key('reset_time_label'),
                  textAlign: TextAlign.center,
                  style: AppTypography.label.copyWith(
                    fontSize: 14,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              PlateStepButton(
                key: const Key('reset_hour_plus'),
                icon: Icons.add,
                onTap: () => onChangedHour((resetHour + 1) % 24),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
