import 'diet_settings.dart';
import 'meal_entry.dart';

/// 특정 날짜(`YYYY-MM-DD`)의 설정 스냅샷과 해당 날의 식사 기록 목록
class DailyRecord {
  const DailyRecord({
    required this.date,
    required this.settingsSnapshot,
    required this.entries,
    this.fromDatabase = true,
    this.hasPersistedSnapshot = false,
  });

  final String date;
  final DietSettings settingsSnapshot;
  final List<MealEntry> entries;
  final bool fromDatabase;
  final bool hasPersistedSnapshot;
}

/// 달력 막대 그래프용 날짜별 칼로리·목표 요약 데이터
class DailyCalorieSummary {
  const DailyCalorieSummary({
    required this.date,
    required this.totalCalories,
    required this.mealCount,
    required this.settingsSnapshot,
  });

  final String date;
  final double totalCalories;
  final int mealCount;
  final DietSettings settingsSnapshot;

  double get targetCalories => settingsSnapshot.targetCalories.toDouble();
}
