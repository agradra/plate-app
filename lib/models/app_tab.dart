/// 메인 화면의 3개 탭 정의 (좌 -> 우 순서: 설정, 운동, 식단)
enum AppTab {
  settings(label: '설정'),
  workout(label: '운동'),
  diet(label: '식단');

  const AppTab({required this.label});

  final String label;

  static AppTab fromIndex(int index) {
    return AppTab.values[index.clamp(0, AppTab.values.length - 1)];
  }
}
