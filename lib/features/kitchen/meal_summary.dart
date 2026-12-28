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

/// One line of the totals: a food over the whole meal, and how many of it were
/// chosen in extra rounds (PRD F4, FR-4.10).
class FoodTotal extends FoodQuantity {
  const FoodTotal(super.food, super.quantity, {this.extraQuantity = 0});

  final int extraQuantity;
}

/// What one child chose in one round (PRD F3, FR-3.4; PRD F4, FR-4.9).
class ChildChoice {
  const ChildChoice({
    required this.child,
    required this.foods,
    required this.refused,
    required this.round,
    required this.choseAt,
    this.firstRefusedAt,
  });

  final Child child;

  /// In board order; empty when the child did not want to eat, or when the
  /// saved foods could not be read.
  final List<FoodQuantity> foods;

  /// The child does not want to eat, as saved in the progress record.
  final bool refused;
  final int round;

  /// When this round was saved.
  final DateTime choseAt;

  /// Set on round 1 of a child who refused first and then chose a plate
  /// (PRD F4, FR-4.17).
  final DateTime? firstRefusedAt;

  bool get isExtraRound => round > 1;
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
  ///
  /// The progress record decides what counts, because it is saved after the
  /// foods: foods of a round it does not confirm, or of a child it still marks
  /// as refused, come from an interrupted save and are left out of the rows
  /// and of the totals (PRD F4, section 11).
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
    final extra = <String, int>{};

    for (final child in children) {
      final p =
          progressOf[child.id] ??
          ChildMealProgress(sessionId: session.id, childId: child.id);
      final choseAt = p.choseAt;
      if (choseAt == null) {
        pending.add(PendingChild(child, p.status));
        continue;
      }
      if (p.refused) {
        choices.add(
          ChildChoice(
            child: child,
            foods: const [],
            refused: true,
            round: 1,
            choseAt: choseAt,
          ),
        );
        continue;
      }
      for (var round = 1; round <= p.lastSavedRound; round++) {
        final plate = <FoodQuantity>[];
        DateTime? savedAt;
        for (final s in selections) {
          if (s.childId != child.id || s.round != round) continue;
          final food = foods.foodById(s.foodId);
          if (food == null || s.quantity <= 0) continue;
          plate.add(FoodQuantity(food, s.quantity));
          savedAt ??= s.createdAt;
          totals[food.id] = (totals[food.id] ?? 0) + s.quantity;
          if (round > 1) extra[food.id] = (extra[food.id] ?? 0) + s.quantity;
        }
        // Round 1 always has a row: the child counts as "chose".
        final at = round == 1 ? choseAt : savedAt;
        if (at == null) continue;
        choices.add(
          ChildChoice(
            child: child,
            foods: plate..sort(byBoard),
            refused: false,
            round: round,
            choseAt: at,
            firstRefusedAt: round == 1 ? p.refusedAt : null,
          ),
        );
      }
    }
    // By time; rows saved at the same moment keep the order built above
    // (List.sort alone does not promise that).
    final built = {for (final (i, c) in choices.indexed) c: i};
    choices.sort((a, b) {
      final byTime = a.choseAt.compareTo(b.choseAt);
      return byTime != 0 ? byTime : built[a]!.compareTo(built[b]!);
    });

    return MealSummary(
      session: session,
      totals: [
        for (final e in totals.entries)
          FoodTotal(
            foods.foodById(e.key)!,
            e.value,
            extraQuantity: extra[e.key] ?? 0,
          ),
      ]..sort(byBoard),
      choices: choices,
      pending: pending,
      childCount: children.length,
    );
  }

  final MealSession session;

  /// Sum per food over the whole meal; foods nobody chose are left out (FR-3.3).
  final List<FoodTotal> totals;

  /// One row per saved round, in the order they were saved (FR-4.9).
  final List<ChildChoice> choices;

  /// Children without a choice, in the fixed child order.
  final List<PendingChild> pending;
  final int childCount;

  /// "X of Y chose": counts children, not rounds (FR-3.2, FR-4.11).
  int get choseCount => childCount - pending.length;
}
