/// Where a child is in the meal flow (PRD F1, FR-1.4).
enum MealProgressStatus {
  /// Has not started yet.
  waiting('ממתין'),

  /// Finished the "before" handwashing; is at the table.
  atMeal('בארוחה'),

  /// Sent a plate from the choice board (set by F2).
  chose('בחר'),

  /// Finished the "after" handwashing.
  done('סיים');

  const MealProgressStatus(this.labelHe);

  final String labelHe;
}

/// Progress of one child in one meal session. One record per (session, child).
class ChildMealProgress {
  const ChildMealProgress({
    required this.sessionId,
    required this.childId,
    this.status = MealProgressStatus.waiting,
    this.washedBeforeAt,
    this.washedAfterAt,
    this.skippedBefore = false,
    this.skippedAfter = false,
    this.choseAt,
    this.refused = false,
  });

  final String sessionId;
  final String childId;
  final MealProgressStatus status;
  final DateTime? washedBeforeAt;
  final DateTime? washedAfterAt;
  final bool skippedBefore;
  final bool skippedAfter;

  /// When the child pressed "done" on the choice board (PRD F2, FR-2.7).
  final DateTime? choseAt;

  /// The child sent an empty plate and staff saved "does not want to eat" (FR-2.8).
  final bool refused;

  /// The "before" handwashing can start only for a waiting child (FR-1.5, AC-1.14).
  bool get canStartBefore => status == MealProgressStatus.waiting;

  /// Tapping the card of a child at the table reopens the choice board,
  /// without another handwashing (PRD F2, FR-2.10).
  bool get canOpenBoard => status == MealProgressStatus.atMeal;

  /// The staff "finished eating" button is shown only at the table (FR-1.11).
  bool get canStartAfter =>
      status == MealProgressStatus.atMeal || status == MealProgressStatus.chose;

  ChildMealProgress copyWith({
    MealProgressStatus? status,
    DateTime? washedBeforeAt,
    DateTime? washedAfterAt,
    bool? skippedBefore,
    bool? skippedAfter,
    DateTime? choseAt,
    bool? refused,
  }) => ChildMealProgress(
    sessionId: sessionId,
    childId: childId,
    status: status ?? this.status,
    washedBeforeAt: washedBeforeAt ?? this.washedBeforeAt,
    washedAfterAt: washedAfterAt ?? this.washedAfterAt,
    skippedBefore: skippedBefore ?? this.skippedBefore,
    skippedAfter: skippedAfter ?? this.skippedAfter,
    choseAt: choseAt ?? this.choseAt,
    refused: refused ?? this.refused,
  );

  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'childId': childId,
    'status': status.name,
    'washedBeforeAt': washedBeforeAt?.toIso8601String(),
    'washedAfterAt': washedAfterAt?.toIso8601String(),
    'skippedBefore': skippedBefore,
    'skippedAfter': skippedAfter,
    'choseAt': choseAt?.toIso8601String(),
    'refused': refused,
  };

  factory ChildMealProgress.fromJson(Map<String, dynamic> json) =>
      ChildMealProgress(
        sessionId: json['sessionId'] as String,
        childId: json['childId'] as String,
        status: MealProgressStatus.values.byName(json['status'] as String),
        washedBeforeAt: _date(json['washedBeforeAt']),
        washedAfterAt: _date(json['washedAfterAt']),
        skippedBefore: json['skippedBefore'] as bool? ?? false,
        skippedAfter: json['skippedAfter'] as bool? ?? false,
        // F2 fields; records saved by F1 do not have them.
        choseAt: _date(json['choseAt']),
        refused: json['refused'] as bool? ?? false,
      );

  static DateTime? _date(Object? v) =>
      v == null ? null : DateTime.parse(v as String);
}
