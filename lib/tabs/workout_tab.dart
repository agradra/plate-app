import 'package:material_ui/material_ui.dart';
import '../components/common/coming_soon_view.dart';
import '../components/common/icons/dumbbell_icon.dart';
import '../theme/app_colors.dart';

/// 운동 탭 (중앙, index 1) - 우선 Coming Soon 상태 유지
class WorkoutTab extends StatelessWidget {
  const WorkoutTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const ComingSoonView(
      iconWidget: DumbbellIcon(
        size: 26,
        color: AppColors.textSecondary,
        isAnimated: false,
        animateOnHover: false,
      ),
      title: '운동 기록',
      subtitle: 'Coming Soon',
    );
  }
}
