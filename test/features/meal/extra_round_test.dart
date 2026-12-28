import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/features/meal/meal_controller.dart';
import 'package:i_want_more/models/child_meal_progress.dart';
import 'package:i_want_more/models/handwash_step.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/kindergarten.dart';

/// PRD F4: rounds in MealController. Base state: Dani (c1) and Noa (c2) chose,
/// Yoav (c3) refused at 12:44, Maya (c4) is at the meal without a plate.
void main() {
  late Kindergarten k;
  late MealController m;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    k = await Kindergarten.create();
    m = await k.baseState();
  });

  /// Saved selections of [childId]: (round, food, quantity, time).
  Future<List<(int, String, int, DateTime)>> saved(String childId) async => [
    for (final s in await k.repo.loadSelections(m.session!.id))
      if (s.childId == childId) (s.round, s.foodId, s.quantity, s.createdAt),
  ];

  /// Progress of [childId] as stored on the device.
  Future<ChildMealProgress> stored(String childId) async =>
      (await k.repo.loadProgress(m.session!.id))
          .singleWhere((p) => p.childId == childId);

  final at1241 = DateTime(2026, 12, 14, 12, 41);
  final at1244 = DateTime(2026, 12, 14, 12, 44);
  final at1255 = DateTime(2026, 12, 14, 12, 55);
  final daniRound1 = [(1, 'meatball', 2, at1241), (1, 'rice', 1, at1241)];

  test('FR-4.2: opening a round changes only status and round', () async {
    expect(m.startExtraRound('c1'), isTrue);
    for (final p in [m.progressOf('c1'), await stored('c1')]) {
      expect(p.inExtraRound, isTrue);
      expect(p.round, 2);
      expect(p.choseAt, at1241);
      expect(p.refused, isFalse);
      expect(p.refusedAt, isNull);
    }
    expect(await saved('c1'), daniRound1);
    expect(m.extraRoundChildren.map((c) => c.id), ['c1']);
    expect(m.pendingChildren.map((c) => c.id), ['c4', 'c5', 'c6']);
  });

  test('AC-4.3: saving round 2 keeps round 1 as it was', () async {
    m.startExtraRound('c1');
    k.at(12, 55);
    expect(await m.saveChoice('c1', {'meatball': 1}), isTrue);

    expect(await saved('c1'), [...daniRound1, (2, 'meatball', 1, at1255)]);
    final p = await stored('c1');
    expect(p.status, MealProgressStatus.chose);
    expect(p.round, 2);
    expect(p.choseAt, at1241);
    expect(p.canStartExtraRound, isTrue);
  });

  test('AC-4.12: a third round; cancelling it goes back to round 2', () async {
    m.startExtraRound('c1');
    await m.saveChoice('c1', {'meatball': 1});
    m.startExtraRound('c1');
    expect(m.progressOf('c1').round, 3);
    expect(await m.cancelExtraRound('c1'), isTrue);
    expect((await stored('c1')).round, 2);
    expect((await stored('c1')).status, MealProgressStatus.chose);

    m.startExtraRound('c1');
    await m.saveChoice('c1', {'rice': 2});
    expect((await saved('c1')).map((s) => s.$1), [1, 1, 2, 3]);
  });

  test('AC-4.7: cancelling round 2 leaves the child as before', () async {
    final before = (await stored('c1')).toJson();
    m.startExtraRound('c1');
    expect(await m.cancelExtraRound('c1'), isTrue);
    expect((await stored('c1')).toJson(), before);
    expect(await saved('c1'), daniRound1);
  });

  test('FR-4.5: an empty plate in an extra round saves nothing', () async {
    m.startExtraRound('c1');
    expect(await m.saveChoice('c1', {}), isFalse);
    expect(m.progressOf('c1').inExtraRound, isTrue);
    expect(m.progressOf('c1').refused, isFalse);
    expect(await saved('c1'), daniRound1);
  });

  test('only an extra round can be cancelled', () async {
    expect(await m.cancelExtraRound('c1'), isFalse); // chose
    expect(await m.cancelExtraRound('c4'), isFalse); // first round, at meal
    expect(m.progressOf('c4').status, MealProgressStatus.atMeal);
    expect(m.progressOf('c4').round, 1);
  });

  for (final skipped in [false, true]) {
    test('AC-4.10: "after" washing drops the open round '
        '(skipped: $skipped)', () async {
      m.startExtraRound('c1');
      await m.completeHandwash('c1', HandwashPhase.after, skipped: skipped);
      final p = await stored('c1');
      expect(p.status, MealProgressStatus.done);
      expect(p.round, 1);
      expect(p.choseAt, at1241);
      expect(await saved('c1'), daniRound1);
      expect(m.extraRoundChildren, isEmpty);
    });
  }

  test('"after" washing keeps a saved round 2', () async {
    m.startExtraRound('c1');
    await m.saveChoice('c1', {'meatball': 1});
    await m.completeHandwash('c1', HandwashPhase.after);
    expect((await stored('c1')).round, 2);
    expect(await saved('c1'), hasLength(3));
  });

  test('first round without a plate, then "finished eating": the round stays '
      '1 and no choice is saved', () async {
    await m.completeHandwash('c4', HandwashPhase.after);
    final p = await stored('c4');
    expect(p.status, MealProgressStatus.done);
    expect(p.round, 1);
    expect(p.choseAt, isNull);
    expect(p.refused, isFalse);
    expect(p.refusedAt, isNull);
    expect(await saved('c4'), isEmpty);
    expect(m.pendingChildren.map((c) => c.id), contains('c4'));
  });

  test('FR-4.1: no extra round without a saved plate', () async {
    for (final id in ['c3', 'c4', 'c5']) {
      final before = m.progressOf(id).toJson();
      expect(m.startExtraRound(id), isFalse, reason: id);
      expect(m.progressOf(id).toJson(), before, reason: id);
    }
    await m.completeHandwash('c1', HandwashPhase.after);
    expect(m.startExtraRound('c1'), isFalse); // done
  });

  test('AC-4.17: a double tap opens one round', () async {
    expect([m.startExtraRound('c1'), m.startExtraRound('c1')], [true, false]);
    expect((await stored('c1')).round, 2);
  });

  test('AC-4.18: a double "done" saves round 2 once', () async {
    m.startExtraRound('c1');
    k.at(12, 55);
    final results = await Future.wait([
      m.saveChoice('c1', {'meatball': 1}),
      m.saveChoice('c1', {'meatball': 1}),
    ]);
    expect(results.where((r) => r), hasLength(1));
    expect(await saved('c1'), [...daniRound1, (2, 'meatball', 1, at1255)]);
  });

  test('AC-4.13 / AC-4.14: rounds survive a restart', () async {
    m.startExtraRound('c1');
    await m.saveChoice('c1', {'meatball': 1});
    m.startExtraRound('c2');

    final restarted = k.meal();
    await restarted.openMeal(MealType.lunch);
    expect(restarted.progressOf('c1').status, MealProgressStatus.chose);
    expect(restarted.progressOf('c1').round, 2);
    expect(restarted.progressOf('c2').inExtraRound, isTrue);
    // The next plate is still round 2, not 3 (AC-4.9).
    await restarted.saveChoice('c2', {'rice': 1});
    expect((await saved('c2')).last.$1, 2);
  });

  test('no round is opened or cancelled in a closed meal', () async {
    m.startExtraRound('c1');
    await m.closeMeal();
    expect(m.startExtraRound('c2'), isFalse);
    expect(await m.cancelExtraRound('c1'), isFalse);
    expect(await saved('c1'), daniRound1);
  });

  group('a child who refused (FR-4.16, FR-4.17)', () {
    test('the refusal is saved with its time', () async {
      final p = await stored('c3');
      expect(p.refused, isTrue);
      expect(p.refusedAt, at1244);
      expect(p.choseAt, at1244);
    });

    test('AC-4.11: the next plate is round 1; the refusal is kept', () async {
      k.at(12, 55);
      expect(await m.saveChoice('c3', {'pasta': 1}), isTrue);
      final p = await stored('c3');
      expect(p.status, MealProgressStatus.chose);
      expect(p.round, 1);
      expect(p.refused, isFalse);
      expect(p.choseAt, at1255);
      expect(p.refusedAt, at1244);
      expect(await saved('c3'), [(1, 'pasta', 1, at1255)]);
      expect(p.canStartExtraRound, isTrue);

      // An extra round keeps the refusal time too.
      m.startExtraRound('c3');
      await m.saveChoice('c3', {'rice': 1});
      expect((await stored('c3')).refusedAt, at1244);
      expect((await stored('c3')).choseAt, at1255);
    });

    test('AC-4.21: another empty plate changes nothing', () async {
      final before = (await stored('c3')).toJson();
      k.at(12, 55);
      expect(await m.saveChoice('c3', {}), isFalse);
      expect((await stored('c3')).toJson(), before);
      expect(m.progressOf('c3').toJson(), before);
      expect(await saved('c3'), isEmpty);
    });
  });
}
