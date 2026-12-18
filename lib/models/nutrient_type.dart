/// 식단에서 기록·표시할 수 있는 8가지 필수 영양소
enum NutrientType {
  carbs(label: '탄수화물', shortLabel: '탄', unit: 'g', hasCalories: true),
  sugar(
    label: '당류',
    shortLabel: '당',
    unit: 'g',
    hasCalories: false,
    parent: NutrientType.carbs,
  ),
  protein(label: '단백질', shortLabel: '단', unit: 'g', hasCalories: true),
  fat(label: '지방', shortLabel: '지', unit: 'g', hasCalories: true),
  saturatedFat(
    label: '포화지방',
    shortLabel: '포화',
    unit: 'g',
    hasCalories: false,
    parent: NutrientType.fat,
  ),
  transFat(
    label: '트랜스지방',
    shortLabel: '트랜스',
    unit: 'g',
    hasCalories: false,
    parent: NutrientType.fat,
  ),
  sodium(label: '나트륨', shortLabel: '나트륨', unit: 'mg', hasCalories: false),
  cholesterol(
    label: '콜레스테롤',
    shortLabel: '콜레스테롤',
    unit: 'mg',
    hasCalories: false,
  );

  const NutrientType({
    required this.label,
    required this.shortLabel,
    required this.unit,
    required this.hasCalories,
    this.parent,
  });

  final String label;
  final String shortLabel;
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
