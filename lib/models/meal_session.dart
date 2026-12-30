import 'meal_type.dart';

enum MealSessionStatus { open, closed }

/// One concrete meal on one day (PRD F1, section 11; PRD F3, FR-3.8).
/// A closed session is kept as history, never deleted.
/// At most one open session exists per [date] and [mealType].
class MealSession {
  const MealSession({
    required this.id,
    required this.date,
    required this.mealType,
    required this.status,
    required this.openedAt,
    this.closedAt,
    this.soldOutFoodIds = const {},
  });

  final String id;

  /// Local calendar day, formatted yyyy-MM-dd.
  final String date;
  final MealType mealType;
  final MealSessionStatus status;
  final DateTime openedAt;

  /// When staff closed the meal; null while it is open.
  final DateTime? closedAt;

  /// Foods that ran out during this meal (PRD F6, FR-6.8, FR-6.9). Kept as
  /// history after the meal is closed.
  final Set<String> soldOutFoodIds;

  bool get isOpen => status == MealSessionStatus.open;

  MealSession copyWith({
    MealSessionStatus? status,
    DateTime? closedAt,
    Set<String>? soldOutFoodIds,
  }) => MealSession(
    id: id,
    date: date,
    mealType: mealType,
    status: status ?? this.status,
    openedAt: openedAt,
    closedAt: closedAt ?? this.closedAt,
    soldOutFoodIds: soldOutFoodIds ?? this.soldOutFoodIds,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'mealType': mealType.name,
    'status': status.name,
    'openedAt': openedAt.toIso8601String(),
    'closedAt': closedAt?.toIso8601String(),
    'soldOutFoodIds': soldOutFoodIds.toList(),
  };

  factory MealSession.fromJson(Map<String, dynamic> json) => MealSession(
    id: json['id'] as String,
    date: json['date'] as String,
    mealType: MealType.values.byName(json['mealType'] as String),
    status: MealSessionStatus.values.byName(json['status'] as String),
    openedAt: DateTime.parse(json['openedAt'] as String),
    // Sessions saved before F3 have no closedAt.
    closedAt: json['closedAt'] == null
        ? null
        : DateTime.parse(json['closedAt'] as String),
    // Sessions saved before F6 have no soldOutFoodIds; an unreadable list
    // must not lose the meal.
    soldOutFoodIds: switch (json['soldOutFoodIds']) {
      final List<dynamic> ids => ids.whereType<String>().toSet(),
      _ => const {},
    },
  );
}
