import 'package:material_ui/material_ui.dart';
import '../components/common/coming_soon_view.dart';

/// 운동 탭 (중앙, index 1) - 우선 Coming Soon 상태 유지
class WorkoutTab extends StatelessWidget {
  const WorkoutTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const ComingSoonView(
      icon: Icons.fitness_center_outlined,
      title: '운동 기록',
      subtitle: 'Coming Soon',
    );
  }
}
