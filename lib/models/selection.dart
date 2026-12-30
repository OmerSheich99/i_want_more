/// State of a selection. A [replaced] food is kept, never deleted (PRD F5,
/// FR-5.9). "Ready" from PRD v1.0 comes in a later sprint.
enum SelectionStatus { selected, replaced }

/// How much of a food was eaten (PRD F5, FR-5.3). No value means "not
/// documented", which is not the same as [none] (FR-5.4).
enum AmountEaten {
  none('לא נגע'),
  little('מעט'),
  half('חצי'),
  all('הכול');

  const AmountEaten(this.labelHe);

  final String labelHe;
}

/// Why a food was replaced (PRD F5, FR-5.7).
enum ReplaceReason {
  beforeServing('הוחלף לפני הגשה'),
  afterOneBite('נאכל ביס אחד והוחלף');

  const ReplaceReason(this.labelHe);

  final String labelHe;
}

/// One food on a child's plate in one meal (PRD F2, FR-2.7, section 11;
/// PRD F5, section 11).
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
    this.amountEaten,
    this.replacedById,
    this.replaceReason,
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

  /// How much of the whole [quantity] was eaten; null is "not documented".
  final AmountEaten? amountEaten;

  /// On a replaced food: id of the food that came instead of it.
  final String? replacedById;

  /// On a replaced food: why.
  final ReplaceReason? replaceReason;

  bool get isReplaced => status == SelectionStatus.replaced;

  /// The same food with another mark; null clears it (FR-5.3).
  Selection withAmount(AmountEaten? amount) => _with(
    status: status,
    amountEaten: amount,
    replacedById: replacedById,
    replaceReason: replaceReason,
  );

  /// The same food, replaced by the selection [newId]. An earlier mark stays
  /// on it (FR-5.9).
  Selection replacedBy(String newId, ReplaceReason reason) => _with(
    status: SelectionStatus.replaced,
    amountEaten: amountEaten,
    replacedById: newId,
    replaceReason: reason,
  );

  /// The same food as before it was replaced (FR-5.11).
  Selection restored() =>
      _with(status: SelectionStatus.selected, amountEaten: amountEaten);

  Selection _with({
    required SelectionStatus status,
    AmountEaten? amountEaten,
    String? replacedById,
    ReplaceReason? replaceReason,
  }) => Selection(
    id: id,
    sessionId: sessionId,
    childId: childId,
    foodId: foodId,
    quantity: quantity,
    round: round,
    createdAt: createdAt,
    status: status,
    amountEaten: amountEaten,
    replacedById: replacedById,
    replaceReason: replaceReason,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'sessionId': sessionId,
    'childId': childId,
    'foodId': foodId,
    'quantity': quantity,
    'round': round,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    'amountEaten': amountEaten?.name,
    'replacedById': replacedById,
    'replaceReason': replaceReason?.name,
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
    // F5 fields; selections saved by F2 and F4 do not have them. A value that
    // is not known is read as "none given", so the food itself is not lost.
    amountEaten: AmountEaten.values.asNameMap()[json['amountEaten']],
    replacedById: json['replacedById'] as String?,
    replaceReason: ReplaceReason.values.asNameMap()[json['replaceReason']],
  );
}
