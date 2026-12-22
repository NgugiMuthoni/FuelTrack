/// A fuel category. isActive is false for categories retained only for old sales.
class FuelType {
  const FuelType({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.isActive,
  });

  final int id;
  final String name;
  final DateTime createdAt;
  final bool isActive;

  factory FuelType.fromMap(Map<String, Object?> map) {
    return FuelType(
      id: map['id'] as int,
      name: map['name'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      isActive: (map['is_active'] as int) == 1,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'created_at': createdAt.toUtc().toIso8601String(),
      'is_active': isActive ? 1 : 0,
    };
  }
}
