import '../../data/food_repository.dart';
import '../../models/child.dart';
import '../../models/child_meal_progress.dart';
import '../../models/food.dart';
import '../../models/meal_session.dart';
import '../../models/saved_plate.dart';
import '../../models/selection.dart';

/// A food with a quantity: one line of the totals or of a child's plate.
class FoodQuantity {
  const FoodQuantity(this.food, this.quantity);

  final Food food;
  final int quantity;
}

/// One line of the totals: a food over the whole meal, how many of it were
/// chosen in extra rounds (PRD F4, FR-4.10) and how many came instead of
/// another food (PRD F5, FR-5.13). No food is in both parts.
class FoodTotal extends FoodQuantity {
  const FoodTotal(
    super.food,
    super.quantity, {
    this.extraQuantity = 0,
    this.replacementQuantity = 0,
  });

  final int extraQuantity;
  final int replacementQuantity;
}

/// One food of a row (PRD F5, FR-5.12, FR-5.17).
class PlateFood extends FoodQuantity {
  const PlateFood(
    super.food,
    super.quantity, {
    this.replaced = false,
    this.amountEaten,
  });

  final bool replaced;

  /// Null is "not documented".
  final AmountEaten? amountEaten;
}

/// What a replacement came instead of, and why (PRD F5, FR-5.12). Either may
/// be null in damaged data.
class ReplacementInfo {
  const ReplacementInfo(this.food, this.reason);

  final Food? food;
  final ReplaceReason? reason;
}

/// What one child chose in one round (PRD F3, FR-3.4; PRD F4, FR-4.9), or one
/// replacement (PRD F5, FR-5.12).
class ChildChoice {
  const ChildChoice({
    required this.child,
    required this.foods,
    required this.refused,
    required this.round,
    required this.choseAt,
    this.firstRefusedAt,
    this.replacement,
  });

  final Child child;

  /// In board order; empty when the child did not want to eat, or when the
  /// saved foods could not be read.
  final List<PlateFood> foods;

  /// The child does not want to eat, as saved in the progress record.
  final bool refused;
  final int round;

  /// When this round was saved, or the food was replaced.
  final DateTime choseAt;

  /// Set on round 1 of a child who refused first and then chose a plate
  /// (PRD F4, FR-4.17).
  final DateTime? firstRefusedAt;

  /// Set on a row of its own for a food that replaced another one.
  final ReplacementInfo? replacement;

  bool get isExtraRound => round > 1;

  /// Highlighted means there is something new to prepare (PRD F5, FR-5.12):
  /// an extra round or a replacement, unless all of it was replaced since.
  bool get isHighlighted =>
      (isExtraRound || replacement != null) && foods.any((f) => !f.replaced);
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
  /// foods. Which rounds and foods count is decided by [SavedPlate.of], the
  /// same rule as on S06 and in the reminder (PRD F5, section 11).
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
    final byReplacement = <String, int>{};
    void add(Map<String, int> sums, String foodId, int quantity) =>
        sums[foodId] = (sums[foodId] ?? 0) + quantity;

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
      for (final plate in SavedPlate.of(p, selections)) {
        final chosen = <PlateFood>[];
        for (final item in plate.items) {
          final s = item.selection;
          final food = foods.foodById(s.foodId);
          if (food == null || s.quantity <= 0) continue;
          final shown = PlateFood(
            food,
            s.quantity,
            replaced: s.isReplaced,
            amountEaten: s.amountEaten,
          );
          // Never served, so not to prepare. After one bite it was already
          // prepared and still counts (PRD F5, FR-5.13).
          final counts = s.replaceReason != ReplaceReason.beforeServing;
          final replaces = item.replaces;
          if (counts) {
            add(totals, food.id, s.quantity);
            if (replaces != null) {
              add(byReplacement, food.id, s.quantity);
            } else if (plate.round > 1) {
              add(extra, food.id, s.quantity);
            }
          }
          if (replaces == null) {
            chosen.add(shown);
          } else {
            choices.add(
              ChildChoice(
                child: child,
                foods: [shown],
                refused: false,
                round: plate.round,
                choseAt: s.createdAt,
                replacement: ReplacementInfo(
                  foods.foodById(replaces.foodId),
                  replaces.replaceReason,
                ),
              ),
            );
          }
        }
        // Round 1 always has a row: the child counts as "chose".
        if (plate.round > 1 && chosen.isEmpty) continue;
        choices.add(
          ChildChoice(
            child: child,
            foods: chosen..sort(byBoard),
            refused: false,
            round: plate.round,
            choseAt: plate.savedAt,
            firstRefusedAt: plate.round == 1 ? p.refusedAt : null,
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
            replacementQuantity: byReplacement[e.key] ?? 0,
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

  /// One row per saved round (FR-4.9) and per replacement (PRD F5, FR-5.12),
  /// in the order they were saved.
  final List<ChildChoice> choices;

  /// Children without a choice, in the fixed child order.
  final List<PendingChild> pending;
  final int childCount;

  /// "X of Y chose": counts children, not rounds (FR-3.2, FR-4.11).
  int get choseCount => childCount - pending.length;
}
