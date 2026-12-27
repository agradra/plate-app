/// 식단에서 기록·표시할 수 있는 8가지 필수 영양소
enum NutrientType {
  carbs(label: '탄수화물', unit: 'g', hasCalories: true),
  sugar(
    label: '당류',
    unit: 'g',
    hasCalories: false,
    parent: NutrientType.carbs,
  ),
  protein(label: '단백질', unit: 'g', hasCalories: true),
  fat(label: '지방', unit: 'g', hasCalories: true),
  saturatedFat(
    label: '포화지방',
    unit: 'g',
    hasCalories: false,
    parent: NutrientType.fat,
  ),
  transFat(
    label: '트랜스지방',
    unit: 'g',
    hasCalories: false,
    parent: NutrientType.fat,
  ),
  sodium(label: '나트륨', unit: 'mg', hasCalories: false),
  cholesterol(
    label: '콜레스테롤',
    unit: 'mg',
    hasCalories: false,
  );

  const NutrientType({
    required this.label,
    required this.unit,
    required this.hasCalories,
    this.parent,
  });

  final String label;
  final String unit;
  final bool hasCalories;
  final NutrientType? parent;

  static NutrientType? fromName(String name) {
    for (final value in NutrientType.values) {
      if (value.name == name) return value;
    }
    return null;
  }
}
