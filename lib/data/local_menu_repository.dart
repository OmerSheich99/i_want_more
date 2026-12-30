import 'package:shared_preferences/shared_preferences.dart';

import '../models/daily_menu.dart';
import '../models/meal_type.dart';
import 'food_repository.dart';
import 'json_list_store.dart';
import 'menu_repository.dart';

/// [MenuRepository] stored on the device only, as JSON in shared_preferences
/// (PRD F6, FR-6.13, NFR-6.4, NFR-6.8).
class LocalMenuRepository implements MenuRepository {
  LocalMenuRepository(SharedPreferences prefs, this._foods)
    : _store = JsonListStore(prefs);

  static const String menusKey = 'daily_menus_v1';

  final JsonListStore _store;
  final FoodRepository _foods;

  List<DailyMenu> _read() => _store.read(menusKey, DailyMenu.fromJson);

  /// [menu] with only the foods that exist; null if none is left.
  DailyMenu? _known(DailyMenu menu) {
    final ids = {
      for (final id in menu.foodIds)
        if (_foods.foodById(id) != null) id,
    };
    if (ids.isEmpty) return null;
    return DailyMenu(date: menu.date, mealType: menu.mealType, foodIds: ids);
  }

  @override
  Future<DailyMenu?> menuOf(String date, MealType type) async => _read()
      .where((m) => m.date == date && m.mealType == type)
      .map(_known)
      .nonNulls
      .lastOrNull;

  @override
  Future<DailyMenu?> lastMenuBefore(String date, MealType type) async {
    // yyyy-MM-dd sorts like the days themselves.
    final earlier =
        _read()
            .where((m) => m.mealType == type && m.date.compareTo(date) < 0)
            .map(_known)
            .nonNulls
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    return earlier.lastOrNull;
  }

  @override
  Future<void> saveMenu(DailyMenu menu) => _store.write(menusKey, [
    for (final m in _read())
      if (m.date != menu.date || m.mealType != menu.mealType) m.toJson(),
    menu.toJson(),
  ]);
}
