/// Builds meal data the way the app does, for kitchen tests (PRD F3).
library;

import 'package:i_want_more/data/child_repository.dart';
import 'package:i_want_more/data/food_repository.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/data/menu_repository.dart';
import 'package:i_want_more/features/kitchen/kitchen_controller.dart';
import 'package:i_want_more/features/meal/meal_controller.dart';
import 'package:i_want_more/models/handwash_step.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'menus.dart';

/// A meal and a kitchen on the same device, sharing storage and a clock.
class Kindergarten {
  Kindergarten._(this.repo, this.menus, this.day)
    : now = day.add(const Duration(hours: 12));

  /// [day] defaults to 14.12.2026; widget tests pass the real today, because
  /// the app's own screens use the real clock. The three meals of the day have
  /// the example menu (PRD F6).
  static Future<Kindergarten> create({DateTime? day}) async {
    final d = day ?? DateTime(2026, 12, 14);
    return Kindergarten._(
      LocalMealRepository(await SharedPreferences.getInstance()),
      await setExampleMenus(d),
      DateTime(d.year, d.month, d.day),
    );
  }

  final LocalMealRepository repo;
  final MenuRepository menus;
  final DateTime day;
  DateTime now;

  void at(int hour, int minute) =>
      now = DateTime(day.year, day.month, day.day, hour, minute);

  MealController meal() => MealController(
    mealRepository: repo,
    menuRepository: menus,
    childRepository: const SeedChildRepository(),
    clock: () => now,
  );

  KitchenController kitchen() => KitchenController(
    mealRepository: repo,
    childRepository: const SeedChildRepository(),
    foodRepository: const SeedFoodRepository(),
    clock: () => now,
  );

  /// Washes [childId] "before" and saves [plate] at [hour]:[minute].
  Future<void> choose(
    MealController m,
    String childId,
    Map<String, int> plate,
    int hour,
    int minute,
  ) async {
    at(hour, minute);
    await m.completeHandwash(childId, HandwashPhase.before);
    await m.saveChoice(childId, plate);
  }

  /// Opens an extra round for [childId] and saves [plate] at [hour]:[minute].
  Future<void> chooseMore(
    MealController m,
    String childId,
    Map<String, int> plate,
    int hour,
    int minute,
  ) async {
    at(hour, minute);
    m.startExtraRound(childId);
    await m.saveChoice(childId, plate);
  }

  /// PRD F4, section 9, "round 2 state": Dani chose one more meatball.
  Future<MealController> roundTwoState() async {
    final m = await baseState();
    await chooseMore(m, 'c1', {'meatball': 1}, 12, 55);
    return m;
  }

  /// PRD F3, section 9, "base state": an open lunch.
  Future<MealController> baseState() async {
    final m = meal();
    at(12, 30);
    await m.openMeal(MealType.lunch);
    await choose(m, 'c1', {'meatball': 2, 'rice': 1}, 12, 41); // Dani
    await choose(m, 'c2', {'meatball': 1, 'pasta': 1}, 12, 43); // Noa
    await choose(m, 'c3', {}, 12, 44); // Yoav: does not want to eat
    at(12, 45);
    await m.completeHandwash('c4', HandwashPhase.before); // Maya at the meal
    return m;
  }
}
