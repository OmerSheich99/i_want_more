import '../models/board_item.dart';
import '../models/meal_type.dart';
import 'food_repository.dart';

/// The one rule for which foods a child can get in a meal: on the child's safe
/// board AND on the menu of the meal (PRD F2, FR-2.1, FR-2.2; PRD F5, FR-5.8).
/// In the fixed board order, each with its fixed position.
///
/// Used by the choice board and by the replacement dialog, so that both always
/// offer the same foods.
List<BoardItem> availableFoods(
  FoodRepository foods,
  String childId,
  MealType mealType,
) {
  final menu = foods.menuFor(mealType);
  return [
    for (final item in foods.boardFor(childId))
      if (menu.contains(item.foodId)) item,
  ]..sort((a, b) => a.slotIndex.compareTo(b.slotIndex));
}
