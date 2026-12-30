import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/available_foods.dart';
import 'package:i_want_more/data/food_repository.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/features/choice_board/board_controller.dart';
import 'package:i_want_more/features/meal/meal_controller.dart';
import 'package:i_want_more/models/child_meal_progress.dart';
import 'package:i_want_more/models/handwash_step.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:i_want_more/models/saved_plate.dart';
import 'package:i_want_more/models/selection.dart';
import 'package:i_want_more/models/served_foods.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/kindergarten.dart';

/// PRD F5 logic: amounts, replacements, undo and which plates count.
void main() {
  late Kindergarten k;
  late MealController m;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    k = await Kindergarten.create();
    m = await k.baseState();
  });

  /// Foods of a child as "food[=amount][~]", "~" for a replaced one.
  List<String> plate(MealController m, String childId) => [
    for (final p in m.platesOf(childId))
      for (final PlateItem(selection: s) in p.items)
        '${p.round}:${s.foodId}${s.quantity}'
            '${s.amountEaten == null ? '' : '=${s.amountEaten!.name}'}'
            '${s.isReplaced ? '~' : ''}',
  ];

  String idOf(String childId, String foodId, {int round = 1}) => m
      .platesOf(childId)
      .where((p) => p.round == round)
      .expand((p) => p.items)
      .lastWhere((i) => i.selection.foodId == foodId)
      .selection
      .id;

  /// The meal as a restarted app reads it.
  Future<MealController> restarted() async {
    final again = k.meal();
    await again.openMeal(MealType.lunch);
    return again;
  }

  Future<List<String>> stored(String childId) async =>
      plate(await restarted(), childId);

  Future<bool> replace(
    String id,
    String foodId, {
    ReplaceReason reason = ReplaceReason.beforeServing,
    int quantity = 1,
  }) => m.replaceFood(id, foodId: foodId, quantity: quantity, reason: reason);

  void wait(Duration d) => k.now = k.now.add(d);

  group('plates', () {
    test('AC-5.1, AC-5.2: only saved plates, by round', () async {
      expect(plate(m, 'c1'), ['1:meatball2', '1:rice1']);
      for (final id in ['c3', 'c4', 'c5']) {
        expect(m.platesOf(id), isEmpty, reason: id);
        expect(m.hasUndocumented(id), isFalse, reason: id);
        expect(m.isFullyDocumented(id), isFalse, reason: id);
      }
      await k.chooseMore(m, 'c1', {'meatball': 1}, 12, 55);
      expect(plate(m, 'c1'), ['1:meatball2', '1:rice1', '2:meatball1']);
      m.startExtraRound('c1');
      expect(m.platesOf('c1'), hasLength(2));
    });

    test('foods of an interrupted save do not count (F4 rules)', () async {
      Future<void> foodsOnly(String childId, int round) =>
          k.repo.saveSelections(m.session!.id, childId, [
            Selection(
              id: 'interrupted_$childId',
              sessionId: m.session!.id,
              childId: childId,
              foodId: 'bread',
              quantity: 1,
              round: round,
              createdAt: k.now,
            ),
          ], round: round);
      m.startExtraRound('c1');
      await foodsOnly('c1', 2);
      await foodsOnly('c3', 1); // refused
      final again = await restarted();
      expect(plate(again, 'c1'), ['1:meatball2', '1:rice1']);
      expect(again.platesOf('c3'), isEmpty);
      // They cannot be marked or replaced either.
      for (final id in ['interrupted_c1', 'interrupted_c3']) {
        await again.tapAmount(id, AmountEaten.all);
        expect(
          await again.replaceFood(
            id,
            foodId: 'rice',
            quantity: 1,
            reason: ReplaceReason.beforeServing,
          ),
          isFalse,
        );
      }
      expect(await k.repo.loadSelections(m.session!.id), hasLength(6));

      // Saving round 2 again replaces them and leaves round 1 alone.
      await m.saveChoice('c1', {'pasta': 1});
      expect(await stored('c1'), ['1:meatball2', '1:rice1', '2:pasta1']);
    });

    test('AC-5.29: unreadable foods', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(LocalMealRepository.selectionsKey, 'not json');
      final again = await restarted();
      expect(again.platesOf('c1').single.items, isEmpty);
      expect(again.hasUndocumented('c1'), isFalse);
      expect(again.isFullyDocumented('c1'), isFalse);
    });

    test('damaged links lose no food and never loop', () {
      final at = DateTime(2026, 12, 14, 12, 41);
      Selection s(String id, {String? by}) {
        final x = Selection(
          id: id,
          sessionId: 's',
          childId: 'c1',
          foodId: 'rice',
          quantity: 1,
          createdAt: at,
        );
        return by == null ? x : x.replacedBy(by, ReplaceReason.beforeServing);
      }

      List<String> ids(List<Selection> all) => [
        for (final i in SavedPlate.of(
          ChildMealProgress(
            sessionId: 's',
            childId: 'c1',
            status: MealProgressStatus.chose,
            choseAt: at,
          ),
          all,
        ).single.items)
          i.selection.id,
      ];
      expect(ids([s('a', by: 'gone'), s('b')]), ['a', 'b']);
      expect(ids([s('a', by: 'b'), s('b', by: 'a')]), ['a', 'b']);
      expect(ids([s('x'), s('a', by: 'a')]), ['x', 'a']);
    });

    test('round 2 keeps its time when all of it was replaced', () async {
      await k.chooseMore(m, 'c1', {'meatball': 1}, 12, 55);
      k.at(12, 58);
      expect(await replace(idOf('c1', 'meatball', round: 2), 'pasta'), isTrue);
      final p = (await restarted()).platesOf('c1').last;
      expect(p.round, 2);
      expect(p.savedAt, DateTime(2026, 12, 14, 12, 55));
      expect(p.items.first.replacedAt, DateTime(2026, 12, 14, 12, 58));
    });
  });

  group('amounts', () {
    test('AC-5.3, AC-5.4: marked, changed, cleared and saved', () async {
      final meatball = idOf('c1', 'meatball');
      await m.tapAmount(meatball, AmountEaten.half);
      await m.tapAmount(idOf('c1', 'rice'), AmountEaten.all);
      expect(await stored('c1'), ['1:meatball2=half', '1:rice1=all']);
      expect(m.isFullyDocumented('c1'), isTrue);

      await m.tapAmount(meatball, AmountEaten.little);
      expect(await stored('c1'), ['1:meatball2=little', '1:rice1=all']);
      wait(const Duration(seconds: 1));
      await m.tapAmount(meatball, AmountEaten.little);
      expect(await stored('c1'), ['1:meatball2', '1:rice1=all']);
      expect(m.hasUndocumented('c1'), isTrue);
    });

    test('AC-5.23: a double tap does not clear the mark', () async {
      final id = idOf('c1', 'meatball');
      await m.tapAmount(id, AmountEaten.half);
      wait(const Duration(milliseconds: 499));
      await m.tapAmount(id, AmountEaten.half);
      expect(plate(m, 'c1').first, '1:meatball2=half');
      wait(const Duration(milliseconds: 1));
      await m.tapAmount(id, AmountEaten.half);
      expect(plate(m, 'c1').first, '1:meatball2');
    });

    test('quick taps without waiting: the last one is saved', () async {
      final id = idOf('c1', 'meatball');
      await Future.wait([
        for (final a in AmountEaten.values) m.tapAmount(id, a),
      ]);
      expect(await stored('c1'), ['1:meatball2=all', '1:rice1']);
    });

    test('AC-5.8: a child who is done can be marked and stays done', () async {
      await m.completeHandwash('c1', HandwashPhase.after);
      await m.tapAmount(idOf('c1', 'rice'), AmountEaten.little);
      expect((await stored('c1')).last, '1:rice1=little');
      expect(m.progressOf('c1').status, MealProgressStatus.done);
    });
  });

  group('replacement', () {
    test('AC-5.11, AC-5.18: the original stays, the new one is last', () async {
      k.at(12, 50);
      await m.tapAmount(idOf('c2', 'meatball'), AmountEaten.all);
      expect(await replace(idOf('c2', 'pasta'), 'rice'), isTrue);
      expect(await stored('c2'), ['1:meatball1=all', '1:pasta1~', '1:rice1']);
      final items = m.platesOf('c2').single.items;
      expect(items[1].selection.replaceReason, ReplaceReason.beforeServing);
      expect(items[1].replacedAt, DateTime(2026, 12, 14, 12, 50));
      expect(items[2].replaces?.foodId, 'pasta');
      expect(m.platesOf('c2').single.savedAt.minute, 43);

      expect(m.hasUndocumented('c2'), isTrue);
      await m.tapAmount(items[2].selection.id, AmountEaten.all);
      expect(m.isFullyDocumented('c2'), isTrue);
      // A replaced food cannot be marked.
      await m.tapAmount(items[1].selection.id, AmountEaten.all);
      expect(plate(m, 'c2')[1], '1:pasta1~');
    });

    test('AC-5.17: the same food twice, marked separately', () async {
      await replace(idOf('c1', 'meatball'), 'rice', quantity: 2);
      final all = await k.repo.loadSelections(m.session!.id);
      expect(all.map((s) => s.id).toSet(), hasLength(all.length));
      await m.tapAmount(idOf('c1', 'rice'), AmountEaten.half);
      expect(await stored('c1'), ['1:meatball2~', '1:rice2', '1:rice1=half']);
    });

    test('AC-5.22: a double tap replaces once', () async {
      final id = idOf('c2', 'pasta');
      expect(await Future.wait([replace(id, 'rice'), replace(id, 'rice')]), [
        true,
        false,
      ]);
      expect(await stored('c2'), ['1:meatball1', '1:pasta1~', '1:rice1']);
    });

    test('AC-5.27: also for a child who is done', () async {
      await m.completeHandwash('c1', HandwashPhase.after);
      expect(await replace(idOf('c1', 'rice'), 'bread'), isTrue);
      expect(m.progressOf('c1').status, MealProgressStatus.done);
      expect((await stored('c1')).last, '1:bread1');
    });

    test('another round leaves replacements alone', () async {
      await replace(idOf('c1', 'rice'), 'bread');
      await k.chooseMore(m, 'c1', {'rice': 1}, 12, 55);
      expect(await stored('c1'), [
        '1:meatball2',
        '1:rice1~',
        '1:bread1',
        '2:rice1',
      ]);
    });

    test('nothing changes with the same food, or after closing', () async {
      final id = idOf('c2', 'pasta');
      expect(await replace(id, 'pasta'), isFalse);
      expect(await replace('unknown', 'rice'), isFalse);
      expect(await replace(id, 'rice'), isTrue);
      final rice = idOf('c2', 'rice');
      final prefs = await SharedPreferences.getInstance();
      final before = prefs.getString(LocalMealRepository.selectionsKey);
      await m.closeMeal();
      await m.tapAmount(rice, AmountEaten.all);
      expect(await replace(rice, 'bread'), isFalse);
      expect(m.undoTimeLeft(rice), isNull);
      expect(await m.undoReplacement(rice), isFalse);
      expect(prefs.getString(LocalMealRepository.selectionsKey), before);
    });
  });

  group('undo', () {
    test('AC-5.14: back to exactly what it was, with its mark', () async {
      final pasta = idOf('c2', 'pasta');
      await m.tapAmount(pasta, AmountEaten.little);
      final prefs = await SharedPreferences.getInstance();
      Object? data() =>
          jsonDecode(prefs.getString(LocalMealRepository.selectionsKey)!);
      final before = data();
      await replace(pasta, 'rice');
      await m.tapAmount(idOf('c2', 'rice'), AmountEaten.all);
      wait(const Duration(seconds: 40));
      expect(await m.undoReplacement(idOf('c2', 'rice')), isTrue);
      expect(plate(m, 'c2'), ['1:meatball1', '1:pasta1=little']);
      expect(data(), before);
      // The food can be replaced again.
      expect(await replace(pasta, 'bread'), isTrue);
      expect(await stored('c2'), [
        '1:meatball1',
        '1:pasta1=little~',
        '1:bread1',
      ]);
    });

    test('AC-5.15, AC-5.28: until 60 seconds, also after a restart', () async {
      await replace(idOf('c2', 'pasta'), 'rice');
      final rice = idOf('c2', 'rice');
      final start = k.now;
      for (final (seconds, left) in [
        (0, 60),
        (59, 1),
        (60, null),
        (3600, null),
        (-3600, null),
      ]) {
        k.now = start.add(Duration(seconds: seconds));
        for (final meal in [m, await restarted()]) {
          expect(
            meal.undoTimeLeft(rice)?.inSeconds,
            left,
            reason: '$seconds s',
          );
        }
      }
      k.now = start.add(const Duration(seconds: 60));
      expect(await m.undoReplacement(rice), isFalse);
      expect(await stored('c2'), ['1:meatball1', '1:pasta1~', '1:rice1']);
    });

    test('AC-5.16: only the last one of a chain', () async {
      await replace(idOf('c2', 'pasta'), 'rice');
      final rice = idOf('c2', 'rice');
      await replace(rice, 'bread', reason: ReplaceReason.afterOneBite);
      expect(await stored('c2'), [
        '1:meatball1',
        '1:pasta1~',
        '1:rice1~',
        '1:bread1',
      ]);
      expect(await m.undoReplacement(rice), isFalse);
      expect(m.undoTimeLeft(idOf('c2', 'meatball')), isNull);
      expect(await m.undoReplacement(idOf('c2', 'bread')), isTrue);
      expect(await stored('c2'), ['1:meatball1', '1:pasta1~', '1:rice1']);
    });
  });

  group('AC-5.10: available foods', () {
    const foods = SeedFoodRepository();
    List<String> ids(String childId, MealType type) => [
      for (final f in availableFoods(
        foods,
        childId,
        ServedFoods(menu: foods.menuFor(type)),
      ))
        f.foodId,
    ];

    test('safe board and menu, in board order', () {
      expect(ids('c1', MealType.breakfast), [
        'bread',
        'egg',
        'cheese',
        'cucumber',
      ]);
      expect(ids('c3', MealType.breakfast), ['bread', 'cheese', 'cucumber']);
      expect(ids('c4', MealType.lunch), [
        'bread',
        'meatball',
        'rice',
        'cucumber',
      ]);
    });

    test('the choice board shows the same foods', () {
      for (final type in MealType.values) {
        for (final c in ['c1', 'c3', 'c4']) {
          final board = BoardController.forChild(foods, c, type);
          expect(
            board.slots.nonNulls.map((f) => f.id),
            ids(c, type),
            reason: '$c ${type.name}',
          );
        }
      }
    });
  });
}
