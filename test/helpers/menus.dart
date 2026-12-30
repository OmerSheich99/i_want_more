/// The example menu of PRD F6, section 9. It is the fixed menu the app had in
/// Sprint 01, so tests of F1–F5 keep the foods they were written for.
library;

import 'package:i_want_more/core/utils/date_key.dart';
import 'package:i_want_more/data/food_repository.dart';
import 'package:i_want_more/data/local_menu_repository.dart';
import 'package:i_want_more/models/daily_menu.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:i_want_more/models/served_foods.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Map<MealType, Set<String>> exampleMenus = {
  MealType.breakfast: {'bread', 'egg', 'cheese', 'cucumber'},
  MealType.lunch: {'bread', 'meatball', 'rice', 'pasta', 'cucumber'},
  MealType.fruit: {'cucumber', 'apple', 'banana'},
};

ServedFoods exampleServed(MealType type) =>
    ServedFoods(menu: exampleMenus[type]!);

Future<LocalMenuRepository> menuRepository() async => LocalMenuRepository(
  await SharedPreferences.getInstance(),
  const SeedFoodRepository(),
);

/// Sets the example menu for the three meals of [day] ("a set day", F6 section
/// 9). A menu that is already there stays.
Future<LocalMenuRepository> setExampleMenus(DateTime day) async {
  final menus = await menuRepository();
  final date = dateKey(day);
  for (final MapEntry(key: type, value: ids) in exampleMenus.entries) {
    if (await menus.menuOf(date, type) != null) continue;
    await menus.saveMenu(DailyMenu(date: date, mealType: type, foodIds: ids));
  }
  return menus;
}
