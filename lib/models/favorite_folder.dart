/// 즐겨찾기 식단 폴더 모델
class FavoriteFolder {
  const FavoriteFolder({
    required this.id,
    required this.name,
    this.sortOrder = 0,
    required this.createdAt,
  });

  final String id;
  final String name;
  final int sortOrder;
  final DateTime createdAt;

  FavoriteFolder copyWith({
    String? name,
    int? sortOrder,
  }) {
    return FavoriteFolder(
      id: id,
      name: name ?? this.name,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'sort_order': sortOrder,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory FavoriteFolder.fromMap(Map<String, dynamic> map) {
    return FavoriteFolder(
      id: map['id'] as String,
      name: map['name'] as String,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num).toInt(),
      ),
    );
  }
}
