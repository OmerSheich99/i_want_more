import '../models/daily_menu.dart';
import '../models/meal_type.dart';

/// Storage of the daily menus (PRD F6, FR-6.13). A menu that is returned
/// always has at least one food the app knows (NFR-6.4).
abstract class MenuRepository {
  /// The menu of [type] on [date] (yyyy-MM-dd); null when it is not set.
  Future<DailyMenu?> menuOf(String date, MealType type);

  /// The latest menu of [type] from a day before [date], if any (FR-6.6).
  Future<DailyMenu?> lastMenuBefore(String date, MealType type);

  /// Inserts or replaces the menu of (date, mealType).
  Future<void> saveMenu(DailyMenu menu);
}
