import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/child_repository.dart';
import 'package:i_want_more/data/food_repository.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/data/local_menu_repository.dart';
import 'package:i_want_more/features/menu/daily_menu_controller.dart';
import 'package:i_want_more/models/daily_menu.dart';
import 'package:i_want_more/models/meal_session.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:i_want_more/models/selection.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const lunch = MealType.lunch;
  const today = '2026-12-29';
  const exampleLunch = {'bread', 'meatball', 'rice', 'pasta', 'cucumber'};

  late DateTime now;
  late LocalMenuRepository menus;
  late LocalMealRepository meals;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    menus = LocalMenuRepository(prefs, const SeedFoodRepository());
    meals = LocalMealRepository(prefs);
    now = DateTime(2026, 12, 29, 8);
  });

  Future<DailyMenuController> open({MealType? type, String? date}) async {
    final c = DailyMenuController(
      menuRepository: menus,
      mealRepository: meals,
      foodRepository: const SeedFoodRepository(),
      childRepository: const SeedChildRepository(),
      initialType: type,
      fixedDate: date,
      clock: () => now,
    );
    await c.load();
    return c;
  }

  Future<void> save(String date, MealType type, Set<String> ids) =>
      menus.saveMenu(DailyMenu(date: date, mealType: type, foodIds: ids));

  Future<Set<String>?> stored(String date, MealType type) async =>
      (await menus.menuOf(date, type))?.foodIds;

  /// Taps [foodId] as a separate tap, not a double tap.
  MenuTapResult tap(DailyMenuController c, String foodId) {
    now = now.add(const Duration(seconds: 1));
    return c.tapFood(foodId);
  }

  Future<MealSession> openMeal(
    MealType type, {
    int hour = 12,
    String date = today,
  }) async {
    final s = MealSession(
      id: '${date}_${type.name}_$hour',
      date: date,
      mealType: type,
      status: MealSessionStatus.open,
      openedAt: DateTime.parse(date).add(Duration(hours: hour)),
    );
    await meals.saveSession(s);
    return s;
  }

  Future<Set<String>?> soldOut(MealType type) async =>
      (await meals.findOpenSession(today, type))?.soldOutFoodIds;

  group('before the meal', () {
    test('AC-6.3: a tap adds or removes, only in this meal', () async {
      await save(today, lunch, exampleLunch);
      await save(today, MealType.breakfast, {'egg'});
      await save(today, MealType.fruit, {'apple'});
      final c = await open(type: lunch);
      expect(tap(c, 'pasta'), MenuTapResult.changed);
      expect(tap(c, 'apple'), MenuTapResult.changed);
      expect(c.stateOf('pasta'), MenuFoodState.notToday);
      expect(c.stateOf('apple'), MenuFoodState.onMenu);
      expect(c.foodCountOf(lunch), 5);
      await c.saved;
      expect(await stored(today, lunch), {
        'bread', 'meatball', 'rice', 'cucumber', 'apple', //
      });
      expect(await stored(today, MealType.breakfast), {'egg'});
      expect(await stored(today, MealType.fruit), {'apple'});
    });

    test('FR-6.4: the first food sets the menu', () async {
      final c = await open(type: lunch);
      expect(c.foodCountOf(lunch), 0);
      expect(await stored(today, lunch), isNull);
      tap(c, 'rice');
      await c.saved;
      expect(await stored(today, lunch), {'rice'});
    });

    test('AC-6.4: the last food stays', () async {
      await save(today, MealType.fruit, {'apple'});
      final c = await open(type: MealType.fruit);
      expect(tap(c, 'apple'), MenuTapResult.lastFood);
      expect(c.stateOf('apple'), MenuFoodState.onMenu);
      await c.saved;
      expect(await stored(today, MealType.fruit), {'apple'});
    });

    test('FR-6.3: a double tap counts once', () async {
      final c = await open(type: lunch);
      tap(c, 'rice');
      now = now.add(const Duration(milliseconds: 499));
      expect(c.tapFood('rice'), MenuTapResult.ignored);
      expect(c.stateOf('rice'), MenuFoodState.onMenu);
      // Another food, or the same food in another meal, is not a double tap.
      expect(c.tapFood('pasta'), MenuTapResult.changed);
      c.select(MealType.fruit);
      expect(c.tapFood('pasta'), MenuTapResult.changed);
      now = now.add(const Duration(milliseconds: 500));
      c.select(lunch);
      expect(c.tapFood('rice'), MenuTapResult.changed);
      expect(c.stateOf('rice'), MenuFoodState.notToday);
    });

    test('quick taps are all saved', () async {
      final c = await open(type: lunch);
      exampleLunch.forEach(c.tapFood);
      await c.saved;
      expect(await stored(today, lunch), exampleLunch);
    });
  });

  group('copy', () {
    test('AC-6.6: copies the last menu; the old one stays', () async {
      await save('2026-12-28', lunch, {'meatball', 'rice'});
      final c = await open(type: lunch);
      expect(c.previous?.date, '2026-12-28');
      expect(c.copyReplaces, isFalse);
      c.copyPrevious();
      tap(c, 'cucumber');
      tap(c, 'rice');
      await c.saved;
      expect(await stored(today, lunch), {'meatball', 'cucumber'});
      expect(await stored('2026-12-28', lunch), {'meatball', 'rice'});
    });

    test('AC-6.8: nothing to copy; each meal has its own', () async {
      await save('2026-12-28', lunch, {'rice'});
      final c = await open(type: MealType.fruit);
      expect(c.previous, isNull);
      c.copyPrevious();
      await c.saved;
      expect(await stored(today, MealType.fruit), isNull);
      c.select(lunch);
      expect(c.previous?.foodIds, {'rice'});
    });

    test('AC-6.26: a copy replaces what was chosen today', () async {
      await save('2026-12-28', lunch, {'meatball', 'rice'});
      await save(today, lunch, {'bread'});
      final c = await open(type: lunch);
      expect(c.copyReplaces, isTrue);
      c.copyPrevious();
      await c.saved;
      expect(await stored(today, lunch), {'meatball', 'rice'});
    });

    test('AC-6.15: "sold out" is not copied', () async {
      await save('2026-12-28', lunch, {'meatball', 'rice'});
      final s = await openMeal(lunch, date: '2026-12-28');
      await meals.updateSession(
        s.id,
        (s) => s.copyWith(soldOutFoodIds: {'meatball'}),
      );
      final c = await open(type: lunch);
      c.copyPrevious();
      expect(c.stateOf('meatball'), MenuFoodState.onMenu);
      await c.saved;
      expect(await stored(today, lunch), {'meatball', 'rice'});
    });
  });

  group('during the meal', () {
    test('AC-6.9, AC-6.12: "sold out" and back; the menu stays', () async {
      await save(today, lunch, exampleLunch);
      await openMeal(lunch);
      final c = await open(type: lunch);
      tap(c, 'meatball');
      expect(c.stateOf('meatball'), MenuFoodState.soldOut);
      await c.saved;
      expect(await soldOut(lunch), {'meatball'});
      expect(await stored(today, lunch), exampleLunch);
      tap(c, 'meatball');
      expect(c.stateOf('meatball'), MenuFoodState.onMenu);
      await c.saved;
      expect(await soldOut(lunch), isEmpty);
    });

    test('AC-6.13, AC-6.16: a new food is added, then sold out', () async {
      await save(today, lunch, exampleLunch);
      await openMeal(lunch);
      final c = await open(type: lunch);
      tap(c, 'apple');
      expect(c.stateOf('apple'), MenuFoodState.onMenu);
      tap(c, 'apple');
      expect(c.stateOf('apple'), MenuFoodState.soldOut);
      await c.saved;
      final again = await open(type: lunch);
      expect(again.stateOf('apple'), MenuFoodState.soldOut);
      expect(again.foodCountOf(lunch), 6);
    });

    test('FR-6.8: the last food can be sold out', () async {
      await save(today, lunch, {'rice'});
      await openMeal(lunch);
      final c = await open(type: lunch);
      expect(tap(c, 'rice'), MenuTapResult.changed);
      expect(c.stateOf('rice'), MenuFoodState.soldOut);
    });

    test('AC-6.14: a closed meal keeps the mark; a new one starts '
        'without it', () async {
      await save(today, lunch, exampleLunch);
      final first = await openMeal(lunch);
      final c = await open(type: lunch);
      tap(c, 'meatball');
      await c.saved;
      await meals.updateSession(
        first.id,
        (s) => s.copyWith(status: MealSessionStatus.closed),
      );
      await openMeal(lunch, hour: 13);
      final again = await open(type: lunch);
      expect(again.stateOf('meatball'), MenuFoodState.onMenu);
      final history = await meals.loadSessionsOn(today);
      expect(history.first.soldOutFoodIds, {'meatball'});
    });

    test('no copy into a meal that is being served', () async {
      await save('2026-12-28', lunch, {'egg'});
      await save(today, lunch, exampleLunch);
      await openMeal(lunch);
      final c = await open(type: lunch);
      expect(c.isServing(lunch), isTrue);
      c.copyPrevious();
      await c.saved;
      expect(await stored(today, lunch), exampleLunch);
    });

    test('AC-6.18: an open meal without a menu gets one, also by copy, and '
        'then marks "sold out"', () async {
      await save('2026-12-28', lunch, {'rice', 'egg'});
      await openMeal(lunch);
      final c = await open(type: lunch);
      expect(c.isServing(lunch), isFalse);
      c.copyPrevious();
      expect(c.isServing(lunch), isTrue);
      tap(c, 'rice');
      expect(c.stateOf('rice'), MenuFoodState.soldOut);
      await c.saved;
      expect(await stored(today, lunch), {'rice', 'egg'});
    });

    test('FR-6.12: saved choices do not change', () async {
      await save(today, lunch, exampleLunch);
      final s = await openMeal(lunch);
      await meals.saveSelections(s.id, 'c1', [
        Selection(
          id: 'x1',
          sessionId: s.id,
          childId: 'c1',
          foodId: 'meatball',
          quantity: 2,
          round: 1,
          createdAt: now,
        ),
      ], round: 1);
      Future<List<Map<String, dynamic>>> choices() async => [
        for (final x in await meals.loadSelections(s.id)) x.toJson(),
      ];
      final before = await choices();
      final c = await open(type: lunch);
      tap(c, 'meatball');
      await c.saved;
      expect(await choices(), before);
    });
  });

  group('the screen', () {
    test('FR-6.2: starts on the meal opened last, or breakfast', () async {
      expect((await open()).type, MealType.breakfast);
      await openMeal(MealType.fruit, hour: 10);
      await openMeal(lunch, hour: 9);
      expect((await open()).type, MealType.fruit);
      expect((await open(type: lunch)).type, lunch);
    });

    test('AC-6.17: names the children left without food', () async {
      final c = await open();
      expect(c.childrenWithoutFood, isEmpty); // no menu yet
      tap(c, 'egg');
      expect(c.childrenWithoutFood.map((x) => x.name), ['יואב']);
      tap(c, 'bread');
      expect(c.childrenWithoutFood, isEmpty);
    });

    test('AC-6.20: everything sold out: all children', () async {
      await save(today, lunch, {'rice', 'pasta'});
      await openMeal(lunch);
      final c = await open(type: lunch);
      tap(c, 'rice');
      expect(c.childrenWithoutFood.map((x) => x.name), ['מאיה']);
      tap(c, 'pasta');
      expect(c.childrenWithoutFood, hasLength(6));
    });

    test('FR-6.2: a new day moves to it; a running meal keeps its '
        'day', () async {
      await save(today, lunch, exampleLunch);
      final fromHome = await open(type: lunch);
      final fromMeal = await open(type: lunch, date: today);
      now = DateTime(2026, 12, 30, 0, 10);
      await fromHome.refreshDay();
      await fromMeal.refreshDay();
      expect(fromHome.date, '2026-12-30');
      expect(fromHome.foodCountOf(lunch), 0);
      expect(fromHome.previous?.date, today);
      expect(fromMeal.date, today);
      expect(fromMeal.foodCountOf(lunch), 5);
    });

    test('taps before the first load do nothing', () {
      final c = DailyMenuController(
        menuRepository: menus,
        mealRepository: meals,
        foodRepository: const SeedFoodRepository(),
        childRepository: const SeedChildRepository(),
      );
      expect(c.tapFood('rice'), MenuTapResult.ignored);
    });
  });
}
