import '../models/board_item.dart';
import '../models/food.dart';
import '../models/meal_type.dart';
import 'seed_data.dart';

/// Foods, each child's safe board and the menu of each meal (PRD F2, section 11).
/// Sprint 01 reads fixed seed data; management screens (FR-04–FR-07) and
/// Firestore can replace [SeedFoodRepository] later without touching UI code.
abstract class FoodRepository {
  Food? foodById(String id);

  /// The child's safe board, with the fixed position of every food (FR-2.1).
  List<BoardItem> boardFor(String childId);

  /// Ids of the foods on the menu of [type] (FR-2.2).
  Set<String> menuFor(MealType type);

  /// All food ids in their fixed board order (row by row, starting top-right
  /// in RTL). The kitchen totals use this order (PRD F3, NFR-3.4).
  List<String> get boardOrder;
}

class SeedFoodRepository implements FoodRepository {
  const SeedFoodRepository();

  @override
  Food? foodById(String id) {
    for (final f in SeedData.foods) {
      if (f.id == id) return f;
    }
    return null;
  }

  @override
  List<BoardItem> boardFor(String childId) => SeedData.boardFor(childId);

  @override
  Set<String> menuFor(MealType type) => SeedData.menus[type] ?? const {};

  @override
  List<String> get boardOrder => [
    for (final row in SeedData.boardLayout) ...row,
  ];
}
