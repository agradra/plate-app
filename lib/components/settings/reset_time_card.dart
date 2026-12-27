import 'package:material_ui/material_ui.dart';

import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_ui_primitives.dart';
import '../common/time_scrubber.dart';

/// 하루 리셋 시간(기본 AM 04:00) 설정 카드 (원통형 타임 스크러버)
class ResetTimeCard extends StatelessWidget {
  const ResetTimeCard({
    super.key,
    required this.resetHour,
    required this.resetMinute,
    required this.onChangedTime,
    this.embeddedInPopup = false,
  });

  final int resetHour;
  final int resetMinute;
  final void Function(int hour, int minute) onChangedTime;
  final bool embeddedInPopup;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!embeddedInPopup) ...[
          const Text('하루 리셋 시간', style: AppTypography.titleMedium),
          const SizedBox(height: AppSpacing.xs),
        ],
        const Text(
          '매일 이 시간에 다음 날 기록으로 넘어갑니다',
          style: AppTypography.caption,
        ),
        const SizedBox(height: AppSpacing.md),
        TimeScrubber(
          key: const Key('reset_time_scrubber'),
          minutes: resetHour * 60 + resetMinute,
          stepMinutes: 15,
          onChanged: (totalMinutes) {
            onChangedTime(totalMinutes ~/ 60, totalMinutes % 60);
          },
        ),
      ],
    );
    if (embeddedInPopup) return content;
    return PlateSectionCard(child: content);
  }
}
