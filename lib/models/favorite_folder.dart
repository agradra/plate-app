import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// 즐겨찾기 폴더 색상 팔레트 (기본값: 하양)
enum FavoriteFolderColor {
  white('white', '하양', AppColors.textPrimary),
  red('red', '빨강', Color(0xFFEF4444)),
  orange('orange', '주황', Color(0xFFFB923C)),
  yellow('yellow', '노랑', Color(0xFFFACC15)),
  green('green', '초록', Color(0xFF34D399)),
  blue('blue', '파랑', Color(0xFF38BDF8)),
  indigo('indigo', '남색', Color(0xFF6366F1)),
  pink('pink', '핑크', Color(0xFFF472B6));

  const FavoriteFolderColor(this.key, this.label, this.color);

  final String key;
  final String label;
  final Color color;

  static FavoriteFolderColor fromKey(String? key) {
    for (final value in FavoriteFolderColor.values) {
      if (value.key == key) return value;
    }
    return FavoriteFolderColor.white;
  }
}

/// 즐겨찾기 식단 폴더 모델
class FavoriteFolder {
  const FavoriteFolder({
    required this.id,
    required this.name,
    this.color = FavoriteFolderColor.white,
    this.sortOrder = 0,
    required this.createdAt,
  });

  static const int maxCount = 50;

  final String id;
  final String name;
  final FavoriteFolderColor color;
  final int sortOrder;
  final DateTime createdAt;

  FavoriteFolder copyWith({
    String? name,
    FavoriteFolderColor? color,
    int? sortOrder,
  }) {
    return FavoriteFolder(
      id: id,
      name: name ?? this.name,
      color: color ?? this.color,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'color': color.key,
      'sort_order': sortOrder,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory FavoriteFolder.fromMap(Map<String, dynamic> map) {
    return FavoriteFolder(
      id: map['id'] as String,
      name: map['name'] as String,
      color: FavoriteFolderColor.fromKey(map['color'] as String?),
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num).toInt(),
      ),
    );
  }
}
