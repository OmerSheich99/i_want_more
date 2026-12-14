import 'meal_type.dart';

enum MealSessionStatus { open, closed }

/// One concrete meal on one day (PRD F1, section 11).
/// At most one open session exists per [date] and [mealType].
class MealSession {
  const MealSession({
    required this.id,
    required this.date,
    required this.mealType,
    required this.status,
    required this.openedAt,
  });

  final String id;

  /// Local calendar day, formatted yyyy-MM-dd.
  final String date;
  final MealType mealType;
  final MealSessionStatus status;
  final DateTime openedAt;

  bool get isOpen => status == MealSessionStatus.open;

  MealSession copyWith({MealSessionStatus? status}) => MealSession(
        id: id,
        date: date,
        mealType: mealType,
        status: status ?? this.status,
        openedAt: openedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'mealType': mealType.name,
        'status': status.name,
        'openedAt': openedAt.toIso8601String(),
      };

  factory MealSession.fromJson(Map<String, dynamic> json) => MealSession(
        id: json['id'] as String,
        date: json['date'] as String,
        mealType: MealType.values.byName(json['mealType'] as String),
        status: MealSessionStatus.values.byName(json['status'] as String),
        openedAt: DateTime.parse(json['openedAt'] as String),
      );
}
