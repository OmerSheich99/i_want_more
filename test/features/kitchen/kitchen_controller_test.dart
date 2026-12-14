import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/child_repository.dart';
import 'package:i_want_more/data/food_repository.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/features/kitchen/kitchen_controller.dart';
import 'package:i_want_more/features/kitchen/meal_summary.dart';
import 'package:i_want_more/features/meal/meal_controller.dart';
import 'package:i_want_more/models/child_meal_progress.dart';
import 'package:i_want_more/models/handwash_step.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A meal and a kitchen on the same device, sharing storage and a clock.
class Kindergarten {
  Kindergarten._(this.repo);

  static Future<Kindergarten> create() async => Kindergarten._(
    LocalMealRepository(await SharedPreferences.getInstance()),
  );

  final LocalMealRepository repo;
  DateTime now = DateTime(2026, 12, 14, 12, 0);

  void at(int hour, int minute) => now = DateTime(2026, 12, 14, hour, minute);

  MealController meal() => MealController(
    mealRepository: repo,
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

List<(String, int)> lines(List<FoodQuantity> list) => [
  for (final f in list) (f.food.id, f.quantity),
];

void main() {
  late Kindergarten k;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    k = await Kindergarten.create();
  });

  test('AC-3.1: no open meal today shows nothing', () async {
    final kitchen = k.kitchen();
    await kitchen.load();
    expect(kitchen.loaded, isTrue);
    expect(kitchen.summary, isNull);
    expect(kitchen.sessions, isEmpty);
  });

  test('AC-3.2: header count and totals in board order', () async {
    await k.baseState();
    final kitchen = k.kitchen();
    await kitchen.load();
    final s = kitchen.summary!;
    expect(s.session.mealType, MealType.lunch);
    expect((s.choseCount, s.childCount), (3, 6));
    expect(lines(s.totals), [('meatball', 3), ('rice', 1), ('pasta', 1)]);
  });

  test('AC-3.3: per child, in the order they chose', () async {
    await k.baseState();
    final kitchen = k.kitchen();
    await kitchen.load();
    final choices = kitchen.summary!.choices;
    expect(choices.map((c) => c.child.name), ['דני', 'נועה', 'יואב']);
    expect(lines(choices[0].foods), [('meatball', 2), ('rice', 1)]);
    expect(choices[0].choseAt, DateTime(2026, 12, 14, 12, 41));
    expect(choices.every((c) => c.round == 1), isTrue);
    expect(choices[2].refused, isTrue);
    expect(choices[2].foods, isEmpty);
  });

  test('AC-3.4: children who did not choose yet, with their status', () async {
    await k.baseState();
    final kitchen = k.kitchen();
    await kitchen.load();
    expect(
      [for (final p in kitchen.summary!.pending) (p.child.name, p.status)],
      [
        ('מאיה', MealProgressStatus.atMeal),
        ('איתי', MealProgressStatus.waiting),
        ('שירה', MealProgressStatus.waiting),
      ],
    );
  });

  test('AC-3.5: loading again shows a new choice', () async {
    final m = await k.baseState();
    final kitchen = k.kitchen();
    await kitchen.load();
    k.at(12, 50);
    await m.saveChoice('c4', {'rice': 1});
    await kitchen.load();
    final s = kitchen.summary!;
    expect(s.choseCount, 4);
    expect(lines(s.totals), [('meatball', 3), ('rice', 2), ('pasta', 1)]);
    expect(s.pending.map((p) => p.child.id), ['c5', 'c6']);
  });

  test('AC-3.6: a child who finished eating still counts', () async {
    final m = await k.baseState();
    await m.completeHandwash('c1', HandwashPhase.after);
    expect(m.progressOf('c1').status, MealProgressStatus.done);
    final kitchen = k.kitchen();
    await kitchen.load();
    final s = kitchen.summary!;
    expect(s.choices.first.child.id, 'c1');
    expect(lines(s.totals).first, ('meatball', 3));
  });

  test('AC-3.7: two open meals, the last opened is shown', () async {
    final breakfast = k.meal();
    k.at(8, 0);
    await breakfast.openMeal(MealType.breakfast);
    await k.choose(breakfast, 'c1', {'bread': 1}, 8, 10);
    await k.baseState();

    final kitchen = k.kitchen();
    await kitchen.load();
    expect(kitchen.sessions.map((s) => s.mealType), [
      MealType.breakfast,
      MealType.lunch,
    ]);
    expect(kitchen.summary!.session.mealType, MealType.lunch);

    await kitchen.select(kitchen.sessions.first.id);
    expect(lines(kitchen.summary!.totals), [('bread', 1)]);
    // A reload keeps the meal staff chose.
    await kitchen.load();
    expect(kitchen.summary!.session.mealType, MealType.breakfast);
  });

  test('a meal left open yesterday is not shown today', () async {
    final m = k.meal();
    k.now = DateTime(2026, 12, 13, 12, 0);
    await m.openMeal(MealType.lunch);
    k.at(9, 0);
    final kitchen = k.kitchen();
    await kitchen.load();
    expect(kitchen.summary, isNull);
  });

  group('closing the meal', () {
    test('pending children for the close dialog (FR-3.7)', () async {
      final m = await k.baseState();
      expect(m.pendingChildren.map((c) => c.name), ['מאיה', 'איתי', 'שירה']);
    });

    test('AC-3.10: closing keeps the data and empties the dashboard', () async {
      final m = await k.baseState();
      k.at(13, 5);
      expect(await m.closeMeal(), isTrue);
      expect(m.session!.isOpen, isFalse);

      final kitchen = k.kitchen();
      await kitchen.load();
      expect(kitchen.summary, isNull);

      final closed = (await k.repo.loadSessionsOn('2026-12-14')).single;
      expect(closed.closedAt, DateTime(2026, 12, 14, 13, 5));
      expect(await k.repo.loadSelections(closed.id), hasLength(4));
      expect(await k.repo.loadProgress(closed.id), hasLength(4));
    });

    test('AC-3.11: opening the same meal again starts a new one', () async {
      final m = await k.baseState();
      final closedId = m.session!.id;
      await m.closeMeal();

      k.at(13, 10);
      await m.openMeal(MealType.lunch);
      expect(m.session!.id, isNot(closedId));
      expect(m.session!.isOpen, isTrue);
      expect(
        m.children.every(
          (c) => m.progressOf(c.id).status == MealProgressStatus.waiting,
        ),
        isTrue,
      );
      expect(await k.repo.loadSelections(closedId), hasLength(4));
    });

    test('AC-3.12: a closed meal stays closed after a restart', () async {
      final m = await k.baseState();
      await m.closeMeal();

      final restarted = await Kindergarten.create();
      final sessions = await restarted.repo.loadSessionsOn('2026-12-14');
      expect(sessions.single.isOpen, isFalse);
      expect(
        await restarted.repo.loadSelections(sessions.single.id),
        isNotEmpty,
      );
    });

    test('AC-3.13: a double close closes once', () async {
      final m = await k.baseState();
      final results = await Future.wait([m.closeMeal(), m.closeMeal()]);
      expect(results.where((r) => r), hasLength(1));
      expect(await k.repo.loadSessionsOn('2026-12-14'), hasLength(1));
    });

    test('no choice can be saved into a closed meal', () async {
      final m = await k.baseState();
      await m.closeMeal();
      expect(await m.saveChoice('c4', {'rice': 1}), isFalse);
    });
  });

  test('AC-3.15: corrupted stored data does not crash the kitchen', () async {
    SharedPreferences.setMockInitialValues({
      LocalMealRepository.sessionsKey: '[{"id":',
      LocalMealRepository.selectionsKey: 'not json',
    });
    k = await Kindergarten.create();
    final kitchen = k.kitchen();
    await kitchen.load();
    expect(kitchen.loaded, isTrue);
    expect(kitchen.summary, isNull);
  });
}
