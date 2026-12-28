/// State of a selection. Sprint 01 only creates [selected]; the kitchen
/// states come with F3 and later sprints (PRD v1.0: ready / replaced).
enum SelectionStatus { selected }

/// One food on a child's plate in one meal (PRD F2, FR-2.7, section 11).
class Selection {
  const Selection({
    required this.id,
    required this.sessionId,
    required this.childId,
    required this.foodId,
    required this.quantity,
    this.round = 1,
    this.status = SelectionStatus.selected,
    required this.createdAt,
  });

  final String id;
  final String sessionId;
  final String childId;
  final String foodId;

  /// How many times the child chose this food (1–3, FR-2.5).
  final int quantity;

  /// Plate round, from 1; "another plate" adds a round (PRD F4, FR-4.4).
  final int round;
  final SelectionStatus status;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'sessionId': sessionId,
    'childId': childId,
    'foodId': foodId,
    'quantity': quantity,
    'round': round,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Selection.fromJson(Map<String, dynamic> json) => Selection(
    id: json['id'] as String,
    sessionId: json['sessionId'] as String,
    childId: json['childId'] as String,
    foodId: json['foodId'] as String,
    quantity: json['quantity'] as int,
    round: json['round'] as int? ?? 1,
    status: SelectionStatus.values.byName(json['status'] as String),
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}
