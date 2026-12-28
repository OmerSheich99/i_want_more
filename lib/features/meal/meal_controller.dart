import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/utils/date_key.dart';
import '../../data/child_repository.dart';
import '../../data/meal_repository.dart';
import '../../models/child.dart';
import '../../models/child_meal_progress.dart';
import '../../models/handwash_step.dart';
import '../../models/meal_session.dart';
import '../../models/meal_type.dart';
import '../../models/selection.dart';

/// State of the active meal: which meal is open and where each child is
/// in the flow (PRD F1, FR-1.2, FR-1.4, FR-1.10 – FR-1.14, FR-1.16;
/// PRD F2, FR-2.7, FR-2.8, FR-2.11; PRD F3, FR-3.7 – FR-3.9;
/// PRD F4, FR-4.2 – FR-4.8, FR-4.16, FR-4.17).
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

  /// Children whose plate is being saved right now (double-tap guard, AC-2.15).
  final Set<String> _saving = {};

  /// True while the meal is being closed (double-tap guard, AC-3.13).
  bool _closing = false;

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

  /// Children without a saved choice, in the fixed order. The close-meal
  /// dialog lists them (FR-3.7).
  List<Child> get pendingChildren =>
      _children.where((c) => progressOf(c.id).choseAt == null).toList();

  /// Children with an open extra round, in the fixed order (PRD F4, FR-4.14).
  List<Child> get extraRoundChildren =>
      _children.where((c) => progressOf(c.id).inExtraRound).toList();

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
  /// "before" moves a waiting child to the table; "after" marks the child done
  /// and drops an extra round that was not saved (PRD F4, FR-4.8).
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
          round: current.lastSavedRound,
          washedAfterAt: now,
          skippedAfter: skipped,
        );
    }
    _progress[childId] = updated;
    notifyListeners();
    await _meals.saveProgress(updated);
  }

  /// Opens another round for a child with a saved plate (PRD F4, FR-4.2).
  /// Earlier rounds are not touched.
  ///
  /// The state changes before this returns, so the second tap of a double tap
  /// gets false and does nothing (AC-4.17).
  bool startExtraRound(String childId) {
    final session = _session;
    final current = progressOf(childId);
    if (session == null || !session.isOpen || !current.canStartExtraRound) {
      return false;
    }
    final updated = current.copyWith(
      status: MealProgressStatus.atMeal,
      round: current.round + 1,
    );
    _progress[childId] = updated;
    notifyListeners();
    unawaited(_meals.saveProgress(updated));
    return true;
  }

  /// Ends an open extra round without saving a plate: the child goes back to
  /// the last saved round (PRD F4, FR-4.5). Returns false and changes nothing
  /// if the child is not in an extra round or its plate is being saved.
  Future<bool> cancelExtraRound(String childId) async {
    final session = _session;
    final current = progressOf(childId);
    if (session == null ||
        !session.isOpen ||
        !current.inExtraRound ||
        _saving.contains(childId)) {
      return false;
    }
    final updated = current.copyWith(
      status: MealProgressStatus.chose,
      round: current.lastSavedRound,
    );
    _progress[childId] = updated;
    notifyListeners();
    await _meals.saveProgress(updated);
    return true;
  }

  /// Saves the plate of the child's current round and marks the child "chose"
  /// (FR-2.7; PRD F4, FR-4.4). In a first round an empty [quantities] saves
  /// "does not want to eat" (FR-2.8). A child who refused can still save a
  /// first plate; the time of the refusal is kept (FR-4.16, FR-4.17).
  ///
  /// Returns false and changes nothing if the child cannot save a plate, a
  /// save for the child is already running (AC-2.13, AC-2.15), or the plate is
  /// empty in an extra round or after a refusal (FR-4.5, FR-4.16).
  /// Selections are written first and replace only those of the same round,
  /// so an interrupted save can be repeated safely.
  Future<bool> saveChoice(String childId, Map<String, int> quantities) async {
    final session = _session;
    final current = progressOf(childId);
    final isEmpty = quantities.values.every((q) => q <= 0);
    if (session == null ||
        !session.isOpen ||
        !current.canSavePlate ||
        (isEmpty && (current.inExtraRound || current.refused)) ||
        !_saving.add(childId)) {
      return false;
    }
    try {
      final now = _now();
      await _meals.saveSelections(session.id, childId, [
        for (final e in quantities.entries)
          if (e.value > 0)
            Selection(
              id: '${session.id}_${childId}_r${current.round}_${e.key}',
              sessionId: session.id,
              childId: childId,
              foodId: e.key,
              quantity: e.value,
              round: current.round,
              createdAt: now,
            ),
      ], round: current.round);
      final updated = current.inExtraRound
          // choseAt and refused keep describing the first round.
          ? current.copyWith(status: MealProgressStatus.chose)
          : current.copyWith(
              status: MealProgressStatus.chose,
              choseAt: now,
              refused: isEmpty,
              refusedAt: isEmpty ? current.refusedAt ?? now : null,
            );
      _progress[childId] = updated;
      notifyListeners();
      await _meals.saveProgress(updated);
      return true;
    } finally {
      _saving.remove(childId);
    }
  }

  /// Closes the active meal (FR-3.8). Only its status and closing time
  /// change: every choice and status stays saved as history.
  ///
  /// Returns false and changes nothing if no meal is open or a close is
  /// already running (AC-3.13). Opening the same meal type again later
  /// starts a new meal, because only open meals are continued.
  Future<bool> closeMeal() async {
    final session = _session;
    if (session == null || !session.isOpen || _closing) return false;
    _closing = true;
    try {
      final closed = session.copyWith(
        status: MealSessionStatus.closed,
        closedAt: _now(),
      );
      await _meals.saveSession(closed);
      _session = closed;
      notifyListeners();
      return true;
    } finally {
      _closing = false;
    }
  }
}
