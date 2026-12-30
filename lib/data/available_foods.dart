import '../models/board_item.dart';
import '../models/served_foods.dart';
import 'food_repository.dart';

/// The one rule for which foods a child can get in a meal: on the child's safe
/// board, on the menu of the meal, and not sold out (PRD F2, FR-2.1, FR-2.2;
/// PRD F5, FR-5.8; PRD F6, FR-6.10, FR-6.11). In the fixed board order, each
/// with its fixed position.
///
/// Used by the choice board and by the replacement dialog, so that both always
/// offer the same foods, and by the menu screen to find a child left with none.
List<BoardItem> availableFoods(
  FoodRepository foods,
  String childId,
  ServedFoods served,
) => [
  for (final item in foods.boardFor(childId))
    if (served.has(item.foodId)) item,
]..sort((a, b) => a.slotIndex.compareTo(b.slotIndex));
