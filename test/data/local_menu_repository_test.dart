import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/food_repository.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/data/local_menu_repository.dart';
import 'package:i_want_more/models/daily_menu.dart';
import 'package:i_want_more/models/meal_session.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<LocalMenuRepository> repoWith(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return LocalMenuRepository(
    await SharedPreferences.getInstance(),
    const SeedFoodRepository(),
  );
}

DailyMenu menu(String date, MealType type, Set<String> ids) =>
    DailyMenu(date: date, mealType: type, foodIds: ids);

void main() {
  const lunch = MealType.lunch;

  group('daily menus', () {
    test('a day starts without any menu (FR-6.5)', () async {
      final repo = await repoWith({});
      for (final type in MealType.values) {
        expect(await repo.menuOf('2026-12-29', type), isNull);
        expect(await repo.lastMenuBefore('2026-12-29', type), isNull);
      }
    });

    test('AC-6.16: a menu survives a restart; one per day and meal', () async {
      final repo = await repoWith({});
      await repo.saveMenu(menu('2026-12-29', lunch, {'rice'}));
      await repo.saveMenu(menu('2026-12-29', MealType.fruit, {'apple'}));
      await repo.saveMenu(menu('2026-12-28', lunch, {'bread'}));
      await repo.saveMenu(menu('2026-12-29', lunch, {'rice', 'pasta'}));

      final again = LocalMenuRepository(
        await SharedPreferences.getInstance(),
        const SeedFoodRepository(),
      );
      Future<Set<String>?> ids(String date, MealType type) async =>
          (await again.menuOf(date, type))?.foodIds;
      expect(await ids('2026-12-29', lunch), {'rice', 'pasta'});
      expect(await ids('2026-12-29', MealType.fruit), {'apple'});
      expect(await ids('2026-12-29', MealType.breakfast), isNull);
      expect(await ids('2026-12-28', lunch), {'bread'});
    });

    test('AC-6.7: the latest earlier menu of the same meal', () async {
      final repo = await repoWith({});
      await repo.saveMenu(menu('2026-12-24', lunch, {'rice'})); // Thursday
      await repo.saveMenu(menu('2026-12-09', lunch, {'pasta'}));
      await repo.saveMenu(menu('2026-12-26', MealType.fruit, {'apple'}));
      await repo.saveMenu(menu('2026-12-27', lunch, {'bread'})); // Sunday
      await repo.saveMenu(menu('2026-12-30', lunch, {'egg'}));
      final last = await repo.lastMenuBefore('2026-12-27', lunch);
      expect(last?.date, '2026-12-24');
      expect(last?.foodIds, {'rice'});
    });

    test('AC-6.19: corrupted menus are "not set", and can be set', () async {
      for (final bad in ['[{"date":', '{}', 'not json', '7', '[1, null]']) {
        final repo = await repoWith({LocalMenuRepository.menusKey: bad});
        expect(await repo.menuOf('2026-12-29', lunch), isNull, reason: bad);
        await repo.saveMenu(menu('2026-12-29', lunch, {'rice'}));
        expect((await repo.menuOf('2026-12-29', lunch))?.foodIds, {'rice'});
      }
    });

    test('NFR-6.4: a bad record is skipped, the others are read', () async {
      final repo = await repoWith({
        LocalMenuRepository.menusKey: jsonEncode([
          {'date': '2026-12-29', 'mealType': 'supper', 'foodIds': <String>[]},
          {'date': '2026-12-29', 'mealType': 'lunch'},
          menu('0', lunch, {'rice'}).toJson(),
          menu('2026-12-29', MealType.fruit, {'apple'}).toJson(),
        ]),
      });
      expect(await repo.menuOf('2026-12-29', lunch), isNull);
      expect(await repo.lastMenuBefore('2026-12-29', lunch), isNull);
      expect((await repo.menuOf('2026-12-29', MealType.fruit))?.foodIds, {
        'apple',
      });
    });

    test('NFR-6.4: unknown foods do not count', () async {
      final repo = await repoWith({});
      await repo.saveMenu(menu('2026-12-28', lunch, {'rice', 'pizza'}));
      await repo.saveMenu(menu('2026-12-29', lunch, {'pizza'}));
      expect((await repo.menuOf('2026-12-28', lunch))?.foodIds, {'rice'});
      expect(await repo.menuOf('2026-12-29', lunch), isNull);
      // A day with nothing to copy is passed over.
      expect(
        (await repo.lastMenuBefore('2026-12-30', lunch))?.date,
        '2026-12-28',
      );
    });
  });

  group('sold out on the meal', () {
    final open = MealSession(
      id: 's1',
      date: '2026-12-29',
      mealType: lunch,
      status: MealSessionStatus.open,
      openedAt: DateTime(2026, 12, 29, 12),
    );

    Future<LocalMealRepository> meals() async {
      SharedPreferences.setMockInitialValues({});
      return LocalMealRepository(await SharedPreferences.getInstance());
    }

    test('AC-6.16: is saved with the meal', () async {
      final repo = await meals();
      await repo.saveSession(open);
      await repo.updateSession(
        's1',
        (s) => s.copyWith(soldOutFoodIds: {'meatball'}),
      );
      final again = LocalMealRepository(await SharedPreferences.getInstance());
      final read = await again.findOpenSession('2026-12-29', lunch);
      expect(read?.soldOutFoodIds, {'meatball'});
      expect(read?.openedAt, open.openedAt);
    });

    test('an unknown meal is not created', () async {
      final repo = await meals();
      expect(await repo.updateSession('s1', (s) => s), isNull);
      expect(await repo.loadSessionsOn('2026-12-29'), isEmpty);
    });

    test('AC-6.18: a meal saved before F6 loads, nothing sold out', () async {
      final old = open.toJson()..remove('soldOutFoodIds');
      expect(MealSession.fromJson(old).soldOutFoodIds, isEmpty);
      expect(MealSession.fromJson(old).isOpen, isTrue);
      final bad = open.toJson()..['soldOutFoodIds'] = 'meatball';
      expect(MealSession.fromJson(bad).soldOutFoodIds, isEmpty);
    });
  });
}
