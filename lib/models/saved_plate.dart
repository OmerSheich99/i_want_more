import 'child_meal_progress.dart';
import 'selection.dart';

/// One food of a saved plate and its place in a chain of replacements.
class PlateItem {
  const PlateItem(this.selection, {this.replaces, this.replacedAt});

  final Selection selection;

  /// The food this one came instead of; null for an original choice.
  final Selection? replaces;

  /// When this food was replaced: the time of the new food (PRD F5, section
  /// 11). Null when it was not replaced, or when the new food is missing.
  final DateTime? replacedAt;

  /// Staff can still mark how much of it was eaten. A replaced food is
  /// documented by the reason of the replacement (FR-5.10).
  bool get isUndocumented =>
      !selection.isReplaced && selection.amountEaten == null;
}

/// The foods of one child in one saved round (PRD F5, FR-5.2).
class SavedPlate {
  const SavedPlate({
    required this.round,
    required this.savedAt,
    required this.items,
  });

  final int round;

  /// When the child's choice was saved. A replacement never changes it.
  final DateTime savedAt;

  /// Original choices in saved order, each followed by what replaced it.
  /// Empty when the saved foods of round 1 could not be read.
  final List<PlateItem> items;

  /// The saved plates of the child of [progress], by round, out of all
  /// [selections] of the meal.
  ///
  /// The one rule for which rounds count (PRD F5, section 11): the progress
  /// record is saved after the foods, so foods of a round it does not confirm,
  /// or of a child it still marks as refused, come from an interrupted save
  /// and are left out (PRD F4, section 11).
  static List<SavedPlate> of(
    ChildMealProgress progress,
    Iterable<Selection> selections,
  ) {
    final choseAt = progress.choseAt;
    if (choseAt == null || !progress.hasSavedPlate) return const [];
    final plates = <SavedPlate>[];
    for (var round = 1; round <= progress.lastSavedRound; round++) {
      final foods = [
        for (final s in selections)
          if (s.childId == progress.childId && s.round == round) s,
      ];
      // Round 1 always counts, also when its foods could not be read.
      if (round > 1 && foods.isEmpty) continue;
      plates.add(
        SavedPlate(
          round: round,
          savedAt: round == 1 ? choseAt : _originals(foods).first.createdAt,
          items: _inOrder(foods),
        ),
      );
    }
    return plates;
  }

  /// Foods that did not come instead of another one. Damaged data where every
  /// food replaces another has none; then all of them are returned.
  static List<Selection> _originals(List<Selection> foods) {
    final newIds = {for (final s in foods) s.replacedById};
    final originals = foods.where((s) => !newIds.contains(s.id)).toList();
    return originals.isEmpty ? foods : originals;
  }

  static List<PlateItem> _inOrder(List<Selection> foods) {
    final byId = {for (final s in foods) s.id: s};
    final items = <PlateItem>[];
    final seen = <String>{};
    void addChain(Selection first) {
      Selection? replaces;
      Selection? current = first;
      while (current != null && seen.add(current.id)) {
        final next = byId[current.replacedById];
        items.add(
          PlateItem(current, replaces: replaces, replacedAt: next?.createdAt),
        );
        replaces = current;
        current = next;
      }
    }

    _originals(foods).forEach(addChain);
    foods.forEach(addChain); // whatever damaged links left out
    return items;
  }
}
