import '../../data/food_repository.dart';
import '../../models/child.dart';
import '../../models/child_meal_progress.dart';
import '../../models/food.dart';
import '../../models/meal_session.dart';
import '../../models/selection.dart';

/// A food with a quantity: one line of the totals or of a child's plate.
class FoodQuantity {
  const FoodQuantity(this.food, this.quantity);

  final Food food;
  final int quantity;
}

/// What one child chose in the meal (PRD F3, FR-3.4).
class ChildChoice {
  const ChildChoice({
    required this.child,
    required this.foods,
    required this.refused,
    required this.round,
    required this.choseAt,
  });

  final Child child;

  /// In board order; empty when the child did not want to eat.
  final List<FoodQuantity> foods;
  final bool refused;
  final int round;
  final DateTime choseAt;
}

/// A child with no saved choice yet, and where they are in the flow (FR-3.5).
class PendingChild {
  const PendingChild(this.child, this.status);

  final Child child;
  final MealProgressStatus status;
}

/// Kitchen view of one meal: totals, per-child choices and who is still
/// missing (PRD F3, FR-3.2 – FR-3.5). Built from saved data only; it changes
/// nothing.
class MealSummary {
  const MealSummary({
    required this.session,
    required this.totals,
    required this.choices,
    required this.pending,
    required this.childCount,
  });

  /// Builds the summary of [session].
  ///
  /// A child counts as "chose" once a choice was saved (choseAt is set), also
  /// with an empty plate ("does not want to eat") and after the "after"
  /// handwashing. Foods are listed in the fixed board order (NFR-3.4).
  factory MealSummary.build({
    required MealSession session,
    required List<Child> children,
    required List<ChildMealProgress> progress,
    required List<Selection> selections,
    required FoodRepository foods,
  }) {
    final order = {for (final (i, id) in foods.boardOrder.indexed) id: i};
    int byBoard(FoodQuantity a, FoodQuantity b) =>
        (order[a.food.id] ?? order.length).compareTo(
          order[b.food.id] ?? order.length,
        );

    final progressOf = {for (final p in progress) p.childId: p};
    final choices = <ChildChoice>[];
    final pending = <PendingChild>[];
    final totals = <String, int>{};

    for (final child in children) {
      final p =
          progressOf[child.id] ??
          ChildMealProgress(sessionId: session.id, childId: child.id);
      final choseAt = p.choseAt;
      if (choseAt == null) {
        pending.add(PendingChild(child, p.status));
        continue;
      }
      final plate = <FoodQuantity>[];
      var round = 1;
      for (final s in selections.where((s) => s.childId == child.id)) {
        final food = foods.foodById(s.foodId);
        if (food == null || s.quantity <= 0) continue;
        plate.add(FoodQuantity(food, s.quantity));
        totals[food.id] = (totals[food.id] ?? 0) + s.quantity;
        if (s.round > round) round = s.round;
      }
      choices.add(
        ChildChoice(
          child: child,
          foods: plate..sort(byBoard),
          refused: plate.isEmpty,
          round: round,
          choseAt: choseAt,
        ),
      );
    }
    choices.sort((a, b) => a.choseAt.compareTo(b.choseAt));

    return MealSummary(
      session: session,
      totals: [
        for (final e in totals.entries)
          FoodQuantity(foods.foodById(e.key)!, e.value),
      ]..sort(byBoard),
      choices: choices,
      pending: pending,
      childCount: children.length,
    );
  }

  final MealSession session;

  /// Sum per food over the whole meal; foods nobody chose are left out (FR-3.3).
  final List<FoodQuantity> totals;

  /// Children with a saved choice, in the order they chose.
  final List<ChildChoice> choices;

  /// Children without a choice, in the fixed child order.
  final List<PendingChild> pending;
  final int childCount;

  /// "X of Y chose" (FR-3.2).
  int get choseCount => choices.length;
}
