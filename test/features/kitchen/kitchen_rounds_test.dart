import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/features/kitchen/meal_summary.dart';
import 'package:i_want_more/features/meal/meal_controller.dart';
import 'package:i_want_more/main.dart';
import 'package:i_want_more/models/handwash_step.dart';
import 'package:i_want_more/models/selection.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_driver.dart';
import '../../helpers/kindergarten.dart';

/// PRD F4 in the kitchen: rows and totals per round (FR-4.9 – FR-4.11,
/// FR-4.17) and interrupted saves (section 11).
void main() {
  late Kindergarten k;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<MealSummary> summary() async {
    final kitchen = k.kitchen();
    await kitchen.load();
    return kitchen.summary!;
  }

  /// (child, round, foods) per row.
  List<(String, int, String)> rows(MealSummary s) => [
    for (final c in s.choices)
      (
        c.child.id,
        c.round,
        c.refused
            ? 'refused'
            : c.foods.map((f) => '${f.food.id}${f.quantity}').join(' '),
      ),
  ];

  /// (food, quantity, of which in extra rounds) per line.
  List<(String, int, int)> totals(MealSummary s) => [
    for (final t in s.totals) (t.food.id, t.quantity, t.extraQuantity),
  ];

  const baseRows = [
    ('c1', 1, 'meatball2 rice1'),
    ('c2', 1, 'meatball1 pasta1'),
    ('c3', 1, 'refused'),
  ];
  const baseTotals = [('meatball', 3, 0), ('rice', 1, 0), ('pasta', 1, 0)];

  group('summary', () {
    setUp(() async => k = await Kindergarten.create());

    test('AC-4.4 / AC-4.5: a row per round and the extra part', () async {
      await k.roundTwoState();
      final s = await summary();
      expect(rows(s), [...baseRows, ('c1', 2, 'meatball1')]);
      expect(s.choices.last.choseAt, DateTime(2026, 12, 14, 12, 55));
      expect(s.choices.first.choseAt, DateTime(2026, 12, 14, 12, 41));
      expect(totals(s), [('meatball', 4, 1), ('rice', 1, 0), ('pasta', 1, 0)]);
      expect(s.choseCount, 3);
    });

    test('AC-4.6: an open round changes nothing in the kitchen', () async {
      final m = await k.baseState();
      m.startExtraRound('c1');
      final s = await summary();
      expect(rows(s), baseRows);
      expect(totals(s), baseTotals);
      expect(s.choseCount, 3);
      expect(s.pending.map((p) => p.child.id), ['c4', 'c5', 'c6']);
    });

    test('AC-4.12: three rounds of one child', () async {
      final m = await k.roundTwoState();
      await k.chooseMore(m, 'c1', {'rice': 2}, 13, 0);
      final s = await summary();
      expect(rows(s).where((r) => r.$1 == 'c1').map((r) => r.$2), [1, 2, 3]);
      expect(totals(s), [('meatball', 4, 1), ('rice', 3, 2), ('pasta', 1, 0)]);
      expect(s.choseCount, 3);
    });

    test('AC-4.11: a refusal, then a first plate', () async {
      final m = await k.baseState();
      k.at(12, 55);
      await m.saveChoice('c3', {'pasta': 1});
      final s = await summary();
      expect(rows(s), [
        ('c1', 1, 'meatball2 rice1'),
        ('c2', 1, 'meatball1 pasta1'),
        ('c3', 1, 'pasta1'),
      ]);
      expect(s.choices.last.choseAt, DateTime(2026, 12, 14, 12, 55));
      expect(s.choices.last.firstRefusedAt, DateTime(2026, 12, 14, 12, 44));
      expect(totals(s).last, ('pasta', 2, 0));
      expect(s.choseCount, 3);

      // The note stays on round 1 only.
      await k.chooseMore(m, 'c3', {'rice': 1}, 13, 0);
      final yoav = (await summary()).choices.where((c) => c.child.id == 'c3');
      expect(yoav.map((c) => c.firstRefusedAt != null), [true, false]);
    });

    test('rows saved at the same moment keep the child order', () async {
      final m = await k.baseState();
      for (final id in ['c2', 'c1']) {
        await k.chooseMore(m, id, {'rice': 1}, 12, 55);
      }
      final s = await summary();
      expect(rows(s).skip(3).map((r) => r.$1), ['c1', 'c2']);
    });
  });

  // The foods are saved before the progress record. If the app stops between
  // the two, the kitchen must not show or count those foods.
  group('interrupted save', () {
    late MealController m;
    setUp(() async {
      k = await Kindergarten.create();
      m = await k.baseState();
    });

    /// Writes only the foods, as if the app stopped before the progress.
    Future<void> foodsOnly(String childId, String foodId, int round) =>
        k.repo.saveSelections(m.session!.id, childId, [
          Selection(
            id: '${m.session!.id}_${childId}_r${round}_$foodId',
            sessionId: m.session!.id,
            childId: childId,
            foodId: foodId,
            quantity: 3,
            round: round,
            createdAt: DateTime(2026, 12, 14, 12, 55),
          ),
        ], round: round);

    Future<void> expectBase() async {
      final s = await summary();
      expect(rows(s), baseRows);
      expect(totals(s), baseTotals);
      expect(s.choseCount, 3);
    }

    test('extra round: ignored while open, cancelled or dropped', () async {
      m.startExtraRound('c1');
      await foodsOnly('c1', 'cucumber', 2);
      await expectBase();

      await m.cancelExtraRound('c1');
      await expectBase();

      m.startExtraRound('c1');
      await m.completeHandwash('c1', HandwashPhase.after);
      await expectBase();
    });

    test('extra round: saving again replaces the interrupted foods', () async {
      m.startExtraRound('c1');
      await foodsOnly('c1', 'cucumber', 2);
      await m.saveChoice('c1', {'meatball': 1});
      final s = await summary();
      expect(rows(s).last, ('c1', 2, 'meatball1'));
      expect(totals(s), [('meatball', 4, 1), ('rice', 1, 0), ('pasta', 1, 0)]);
    });

    test('refused child: only the refusal, foods not counted', () async {
      await foodsOnly('c3', 'pasta', 1);
      await expectBase();

      // Saving again replaces them and confirms the plate.
      await m.saveChoice('c3', {'rice': 1});
      final s = await summary();
      expect(rows(s).last, ('c3', 1, 'rice1'));
      expect(totals(s), [('meatball', 3, 0), ('rice', 2, 0), ('pasta', 1, 0)]);
    });

    test('first round: the child is still pending', () async {
      await foodsOnly('c4', 'rice', 1);
      await expectBase();
    });
  });

  test('an unreadable plate is not shown as a refusal', () async {
    k = await Kindergarten.create();
    await k.baseState();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(LocalMealRepository.selectionsKey, 'not json');
    final s = await summary();
    expect(s.choices.map((c) => c.refused), [false, false, true]);
    expect(s.choseCount, 3);
    expect(s.totals, isEmpty);
  });

  group('dashboard', () {
    setUp(() async => k = await Kindergarten.create(day: DateTime.now()));

    Finder label(String text) => find.bySemanticsLabel(text);

    Future<void> openKitchen(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        IWantMoreApp(
          key: UniqueKey(),
          prefs: await SharedPreferences.getInstance(),
          tts: FakeTts(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('מטבח'));
      await tester.pumpAndSettle();
    }

    double borderOf(WidgetTester tester, String text) {
      final box = tester.widget<Container>(
        find
            .descendant(of: label(text), matching: find.byType(Container))
            .first,
      );
      return ((box.decoration! as BoxDecoration).border! as Border).top.width;
    }

    testWidgets('AC-4.4 / AC-4.5: rows in order, round 2 stands out', (
      tester,
    ) async {
      await k.roundTwoState();
      await openKitchen(tester);
      const round1 = 'דני: קציצה ×2, אורז, סבב 1 · 12:41';
      const round2 = 'דני: קציצה, סבב 2 · 12:55';
      final ys = [
        for (final text in [
          round1,
          'נועה: קציצה, פסטה, סבב 1 · 12:43',
          'יואב: לא רוצה לאכול, סבב 1 · 12:44',
          round2,
        ])
          tester.getCenter(label(text)).dy,
      ];
      expect(ys, [...ys]..sort());
      expect(borderOf(tester, round2), greaterThan(borderOf(tester, round1)));

      expect(label('להכנה: קציצה ×4, מזה בסבב נוסף ×1'), findsOneWidget);
      expect(label('להכנה: אורז ×1'), findsOneWidget);
      // "×1" is isolated left-to-right, so it does not show as "1×".
      expect(find.text('מזה בסבב נוסף \u2066×1\u2069'), findsOneWidget);
      expect(find.text('צהריים · 3 מתוך 6 בחרו'), findsOneWidget);
    });

    testWidgets('AC-4.22: the refusal note is kept in a closed meal', (
      tester,
    ) async {
      final m = await k.baseState();
      k.at(12, 55);
      await m.saveChoice('c3', {'pasta': 1});
      const row = 'יואב: פסטה, בהתחלה לא רצה לאכול · 12:44, סבב 1 · 12:55';
      await openKitchen(tester);
      expect(label(row), findsOneWidget);
      expect(find.text('בהתחלה לא רצה לאכול · 12:44'), findsOneWidget);

      k.at(13, 5);
      await m.closeMeal();
      await openKitchen(tester); // a new app on the same stored data
      await tester.tap(find.text('צהריים · נסגרה 13:05'));
      await tester.pumpAndSettle();
      expect(label(row), findsOneWidget);
    });
  });
}
