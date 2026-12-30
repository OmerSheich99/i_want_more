import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/utils/date_key.dart';
import '../../data/child_repository.dart';
import '../../data/meal_repository.dart';
import '../../data/menu_repository.dart';
import '../../models/child.dart';
import '../../models/child_meal_progress.dart';
import '../../models/handwash_step.dart';
import '../../models/meal_session.dart';
import '../../models/meal_type.dart';
import '../../models/saved_plate.dart';
import '../../models/selection.dart';
import '../../models/served_foods.dart';

/// State of the active meal: which meal is open and where each child is
/// in the flow (PRD F1, FR-1.2, FR-1.4, FR-1.10 – FR-1.14, FR-1.16;
/// PRD F2, FR-2.7, FR-2.8, FR-2.11; PRD F3, FR-3.7 – FR-3.9;
/// PRD F4, FR-4.2 – FR-4.8, FR-4.16, FR-4.17;
/// PRD F5, FR-5.3 – FR-5.6, FR-5.9, FR-5.11, FR-5.14;
/// PRD F6, FR-6.5, FR-6.10, FR-6.11, FR-6.13).
class MealController extends ChangeNotifier {
  MealController({
    required MealRepository mealRepository,
    required ChildRepository childRepository,
    required MenuRepository menuRepository,
    DateTime Function()? clock,
  }) : _meals = mealRepository,
       _childrenRepo = childRepository,
       _menus = menuRepository,
       _now = clock ?? DateTime.now;

  /// How long a replacement can be undone (PRD F5, FR-5.11).
  static const Duration undoWindow = Duration(seconds: 60);

  /// A second tap on the same amount within this time is a double tap and does
  /// not clear the mark (PRD F5, FR-5.3).
  static const Duration amountRepeatWindow = Duration(milliseconds: 500);

  final MealRepository _meals;
  final ChildRepository _childrenRepo;
  final MenuRepository _menus;
  final DateTime Function() _now;

  List<Child> _children = const [];
  MealSession? _session;
  ServedFoods _served = const ServedFoods();
  final Map<String, ChildMealProgress> _progress = {};

  /// All foods saved in the active session, of every child and round.
  List<Selection> _selections = [];

  /// The last write of an amount or a replacement; the next one waits for it,
  /// so quick taps reach the storage in the order they were made.
  Future<void> _lastWrite = Future.value();

  ({String id, AmountEaten amount, DateTime at})? _lastAmountTap;

  /// Children whose plate is being saved right now (double-tap guard, AC-2.15).
  final Set<String> _saving = {};

  /// True while the meal is being closed (double-tap guard, AC-3.13).
  bool _closing = false;

  List<Child> get children => _children;
  MealSession? get session => _session;

  /// What can be chosen in the active meal now: the menu of the meal's own
  /// day, also after midnight, without what ran out (PRD F6, section 11).
  ServedFoods get served => _served;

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
  ///
  /// Returns false and changes nothing if the meal has no menu for today
  /// (PRD F6, FR-6.5), also when it was opened before F6 (FR-6.13).
  Future<bool> openMeal(MealType type) async {
    final now = _now();
    final today = dateKey(now);
    final menu = await _menus.menuOf(today, type);
    if (menu == null) return false;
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
    _served = ServedFoods(menu: menu.foodIds, soldOut: session.soldOutFoodIds);
    _progress
      ..clear()
      ..addEntries(
        (await _meals.loadProgress(session.id))
            .map((p) => MapEntry(p.childId, p)),
      );
    _selections = await _meals.loadSelections(session.id);
    notifyListeners();
    return true;
  }

  /// The menu screen changed the menu or "sold out" of a meal and saved it
  /// (PRD F6, FR-6.8). If it is the active meal, the next board and the next
  /// replacement use it at once. Saved choices are not touched (FR-6.12).
  void updateServed(String date, MealType type, ServedFoods served) {
    final session = _session;
    if (session == null ||
        !session.isOpen ||
        session.date != date ||
        session.mealType != type) {
      return;
    }
    _served = served;
    _session = session.copyWith(soldOutFoodIds: served.soldOut);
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
      final plate = [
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
      ];
      await _meals.saveSelections(
        session.id,
        childId,
        plate,
        round: current.round,
      );
      _selections = [
        for (final s in _selections)
          if (s.childId != childId || s.round != current.round) s,
        ...plate,
      ];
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

  /// The saved plates of [childId], by round (PRD F5, FR-5.2).
  List<SavedPlate> platesOf(String childId) =>
      SavedPlate.of(progressOf(childId), _selections);

  Iterable<PlateItem> _itemsOf(String childId) =>
      platesOf(childId).expand((p) => p.items);

  /// Some food of the child has no mark yet (PRD F5, FR-5.5, FR-5.16).
  bool hasUndocumented(String childId) =>
      _itemsOf(childId).any((i) => i.isUndocumented);

  /// Children with a food that has no mark, in the fixed order (PRD F5,
  /// FR-5.16).
  List<Child> get undocumentedChildren =>
      _children.where((c) => hasUndocumented(c.id)).toList();

  /// Everything the child got is documented (PRD F5, FR-5.15). False when
  /// there is nothing to document, or it could not be read.
  bool isFullyDocumented(String childId) =>
      _itemsOf(childId).isNotEmpty && !hasUndocumented(childId);

  /// The saved food [selectionId]; null if it is not on a saved plate or the
  /// meal is closed: a closed meal does not change (PRD F5, FR-5.6).
  PlateItem? _editable(String selectionId) {
    if (_session?.isOpen != true) return null;
    for (final s in _selections) {
      if (s.id != selectionId) continue;
      return _itemsOf(s.childId)
          .where((i) => i.selection.id == selectionId)
          .firstOrNull;
    }
    return null;
  }

  /// A tap on one of the four amounts (PRD F5, FR-5.3): marks it, or clears it
  /// if it is the marked one. Shown at once and then saved.
  Future<void> tapAmount(String selectionId, AmountEaten amount) async {
    final food = _editable(selectionId)?.selection;
    if (food == null || food.isReplaced) return;
    final now = _now();
    final last = _lastAmountTap;
    if (last != null && last.id == selectionId && last.amount == amount) {
      final since = now.difference(last.at);
      if (!since.isNegative && since < amountRepeatWindow) return;
    }
    _lastAmountTap = (id: selectionId, amount: amount, at: now);
    await _change(
      save: [food.withAmount(food.amountEaten == amount ? null : amount)],
    );
  }

  /// Replaces a whole food by [quantity] of [foodId] in the same round (PRD F5,
  /// FR-5.9). The original stays saved, with the reason.
  ///
  /// The state changes before the first await, so the second tap of a double
  /// tap finds the food already replaced and gets false (AC-5.22).
  Future<bool> replaceFood(
    String selectionId, {
    required String foodId,
    required int quantity,
    required ReplaceReason reason,
  }) async {
    final food = _editable(selectionId)?.selection;
    if (food == null ||
        food.isReplaced ||
        food.foodId == foodId ||
        quantity < 1) {
      return false;
    }
    final replacement = Selection(
      // A food has at most one replacement at a time, so this is unique also
      // when the same food is twice on one plate.
      id: '${food.id}_x',
      sessionId: food.sessionId,
      childId: food.childId,
      foodId: foodId,
      quantity: quantity,
      round: food.round,
      createdAt: _now(),
    );
    await _change(save: [food.replacedBy(replacement.id, reason), replacement]);
    return true;
  }

  /// How long the replacement that brought [selectionId] can still be undone;
  /// null when it cannot (PRD F5, FR-5.11): it is not a replacement, was
  /// itself replaced, a minute has passed, or the clock was moved back.
  ///
  /// Counted from the saved time, so it is right after leaving the screen and
  /// after a restart.
  Duration? undoTimeLeft(String selectionId) {
    final item = _editable(selectionId);
    if (item == null || item.replaces == null || item.selection.isReplaced) {
      return null;
    }
    final since = _now().difference(item.selection.createdAt);
    return since.isNegative || since >= undoWindow ? null : undoWindow - since;
  }

  /// Undoes a replacement by mistake (PRD F5, FR-5.11): the original is as it
  /// was, with its mark, and the new food [selectionId] is removed. Returns
  /// false and changes nothing when [undoTimeLeft] is null.
  Future<bool> undoReplacement(String selectionId) async {
    if (undoTimeLeft(selectionId) == null) return false;
    final original = _editable(selectionId)!.replaces!;
    await _change(save: [original.restored()], removeId: selectionId);
    return true;
  }

  /// Changes foods on screen at once, then saves the change in one write.
  Future<void> _change({required List<Selection> save, String? removeId}) {
    final byId = {for (final s in save) s.id: s};
    _selections = [
      for (final s in _selections)
        if (s.id != removeId) byId.remove(s.id) ?? s,
      ...byId.values,
    ];
    notifyListeners();
    Future<void> write() =>
        _meals.updateSelections(save: save, removeIds: {?removeId});
    // A failed write must not stop the ones after it.
    return _lastWrite = _lastWrite.then(
      (_) => write(),
      onError: (Object _) => write(),
    );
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
      final now = _now();
      MealSession close(MealSession s) =>
          s.copyWith(status: MealSessionStatus.closed, closedAt: now);
      // The stored record may be newer than ours: a food marked "sold out" on
      // the menu screen must stay in the history (PRD F6, FR-6.9).
      var closed = await _meals.updateSession(session.id, close);
      if (closed == null) {
        closed = close(session);
        await _meals.saveSession(closed);
      }
      _session = closed;
      notifyListeners();
      return true;
    } finally {
      _closing = false;
    }
  }
}
