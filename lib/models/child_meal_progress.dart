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
    this.refusedAt,
    this.round = 1,
  });

  final String sessionId;
  final String childId;
  final MealProgressStatus status;
  final DateTime? washedBeforeAt;
  final DateTime? washedAfterAt;
  final bool skippedBefore;
  final bool skippedAfter;

  /// When the child pressed "done" in the first round (PRD F2, FR-2.7). An
  /// extra round does not change it; its time is on its selections (PRD F4).
  final DateTime? choseAt;

  /// The child sent an empty plate and staff saved "does not want to eat" (FR-2.8).
  /// Current state: false again once the child chose a first plate (FR-4.16).
  final bool refused;

  /// When the child first refused; kept after a later choice (PRD F4, FR-4.17).
  final DateTime? refusedAt;

  /// Current plate round, from 1. Above 1 while [status] is "at the meal"
  /// means an extra round is open and not saved yet (PRD F4, FR-4.6).
  final int round;

  /// "In an extra round" (PRD F4, FR-4.6).
  bool get inExtraRound => status == MealProgressStatus.atMeal && round > 1;

  /// The last round whose plate was saved, at least 1. Selections of a later
  /// round belong to an open round or to an interrupted save.
  int get lastSavedRound => inExtraRound ? round - 1 : round;

  /// At least one plate was saved; not true for a child who only refused
  /// (PRD F5, FR-5.1).
  bool get hasSavedPlate => choseAt != null && !refused;

  /// "Another plate" is offered to a child with a saved plate (FR-4.1).
  bool get canStartExtraRound => status == MealProgressStatus.chose && !refused;

  /// "Choose a plate" is offered to a child who refused (FR-4.16).
  bool get canChooseFirstPlate => status == MealProgressStatus.chose && refused;

  /// The "before" handwashing can start only for a waiting child (FR-1.5, AC-1.14).
  bool get canStartBefore => status == MealProgressStatus.waiting;

  /// Tapping the card of a child at the table reopens the choice board,
  /// without another handwashing (PRD F2, FR-2.10).
  bool get canOpenBoard => status == MealProgressStatus.atMeal;

  /// A plate can be saved: the child is at the table, or refused before and
  /// now chooses a first plate (PRD F4, FR-4.16).
  bool get canSavePlate => canOpenBoard || canChooseFirstPlate;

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
    DateTime? refusedAt,
    int? round,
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
    refusedAt: refusedAt ?? this.refusedAt,
    round: round ?? this.round,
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
    'refusedAt': refusedAt?.toIso8601String(),
    'round': round,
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
        // F4 fields. Sprint 01 records have neither: they are round 1, and
        // the time of a refusal was saved as choseAt.
        refusedAt: _date(
          json['refusedAt'] ??
              (json['refused'] == true ? json['choseAt'] : null),
        ),
        round: json['round'] as int? ?? 1,
      );

  static DateTime? _date(Object? v) =>
      v == null ? null : DateTime.parse(v as String);
}
