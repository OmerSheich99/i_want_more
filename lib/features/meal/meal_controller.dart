import 'package:flutter/foundation.dart';

import '../../core/utils/date_key.dart';
import '../../data/child_repository.dart';
import '../../data/meal_repository.dart';
import '../../models/child.dart';
import '../../models/child_meal_progress.dart';
import '../../models/handwash_step.dart';
import '../../models/meal_session.dart';
import '../../models/meal_type.dart';

/// State of the active meal: which meal is open and where each child is
/// in the flow (PRD F1, FR-1.2, FR-1.4, FR-1.10 – FR-1.14, FR-1.16).
class MealController extends ChangeNotifier {
  MealController({
    required MealRepository mealRepository,
    required ChildRepository childRepository,
    DateTime Function()? clock,
  }) : _meals = mealRepository,
       _childrenRepo = childRepository,
       _now = clock ?? DateTime.now;

  final MealRepository _meals;
  final ChildRepository _childrenRepo;
  final DateTime Function() _now;

  List<Child> _children = const [];
  MealSession? _session;
  final Map<String, ChildMealProgress> _progress = {};

  List<Child> get children => _children;
  MealSession? get session => _session;

  /// Number of children whose status is "done" (FR-1.16).
  int get doneCount => _children
      .where((c) => progressOf(c.id).status == MealProgressStatus.done)
      .length;

  /// Progress of [childId] in the active session; "waiting" if none saved yet.
  ChildMealProgress progressOf(String childId) =>
      _progress[childId] ??
      ChildMealProgress(sessionId: _session?.id ?? '', childId: childId);

  Child childById(String childId) =>
      _children.firstWhere((c) => c.id == childId);

  /// Opens today's meal of [type], or continues it if already open (FR-1.2, AC-1.2).
  Future<void> openMeal(MealType type) async {
    final now = _now();
    final today = dateKey(now);
    _children = await _childrenRepo.loadChildren();
    var session = await _meals.findOpenSession(today, type);
    if (session == null) {
      session = MealSession(
        id: '${today}_${type.name}_${now.millisecondsSinceEpoch}',
        date: today,
        mealType: type,
        status: MealSessionStatus.open,
        openedAt: now,
      );
      await _meals.saveSession(session);
    }
    _session = session;
    _progress
      ..clear()
      ..addEntries(
        (await _meals.loadProgress(session.id))
            .map((p) => MapEntry(p.childId, p)),
      );
    notifyListeners();
  }

  /// Records the end of a handwashing sequence, completed or skipped by staff
  /// (FR-1.10, FR-1.12, FR-1.13).
  /// "before" moves a waiting child to the table; "after" marks the child done.
  Future<void> completeHandwash(
    String childId,
    HandwashPhase phase, {
    bool skipped = false,
  }) async {
    final current = progressOf(childId);
    final now = _now();
    final ChildMealProgress updated;
    switch (phase) {
      case HandwashPhase.before:
        if (!current.canStartBefore) return;
        updated = current.copyWith(
          status: MealProgressStatus.atMeal,
          washedBeforeAt: now,
          skippedBefore: skipped,
        );
      case HandwashPhase.after:
        if (!current.canStartAfter) return;
        updated = current.copyWith(
          status: MealProgressStatus.done,
          washedAfterAt: now,
          skippedAfter: skipped,
        );
    }
    _progress[childId] = updated;
    notifyListeners();
    await _meals.saveProgress(updated);
  }
}
