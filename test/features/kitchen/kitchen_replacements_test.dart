import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/features/kitchen/meal_summary.dart';
import 'package:i_want_more/features/meal/meal_controller.dart';
import 'package:i_want_more/main.dart';
import 'package:i_want_more/models/selection.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_driver.dart';
import '../../helpers/kindergarten.dart';

/// PRD F5 in the kitchen: rows, highlights and totals after replacements
/// (FR-5.12, FR-5.13), amounts in a closed meal (FR-5.17), and the line in the
/// close dialog (FR-5.16).
///
/// The screen tests change data inside runAsync: [m] was created with real
/// time, and waiting for its writes inside a widget test would never end.
void main() {
  late Kindergarten k;
  late MealController m;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    k = await Kindergarten.create(day: DateTime.now());
    m = await k.baseState();
  });

  const before = ReplaceReason.beforeServing;
  const bite = ReplaceReason.afterOneBite;

  /// Replaces the last [from] of the child in [round] at 12:[minute].
  Future<String> replace(
    String childId,
    String from,
    String to,
    ReplaceReason reason,
    int minute, {
    int round = 1,
  }) async {
    k.at(12, minute);
    final id = m
        .platesOf(childId)
        .where((p) => p.round == round)
        .expand((p) => p.items)
        .lastWhere((i) => i.selection.foodId == from && !i.selection.isReplaced)
        .selection
        .id;
    expect(
      await m.replaceFood(id, foodId: to, quantity: 1, reason: reason),
      isTrue,
    );
    return '${id}_x';
  }

  Future<MealSummary> summary() async {
    final kitchen = k.kitchen();
    await kitchen.load();
    return kitchen.summary!;
  }

  /// "[*]child round|by-replacement minute foods", "*" when highlighted and
  /// "~" for a replaced food.
  List<String> rows(MealSummary s) => [
    for (final c in s.choices)
      '${c.isHighlighted ? '*' : ''}${c.child.id} '
          '${c.replacement == null ? 'r${c.round}' : 'for ${c.replacement!.food!.id} ${c.replacement!.reason!.name}'} '
          '${c.choseAt.minute} '
          '${c.refused ? 'refused' : c.foods.map((f) => '${f.food.id}${f.quantity}${f.replaced ? '~' : ''}').join(' ')}',
  ];

  /// "food quantity[, extra n][, replacement n]".
  List<String> totals(MealSummary s) => [
    for (final t in s.totals)
      '${t.food.id} ${t.quantity}'
          '${t.extraQuantity > 0 ? ' extra ${t.extraQuantity}' : ''}'
          '${t.replacementQuantity > 0 ? ' replacement ${t.replacementQuantity}' : ''}',
  ];

  const dani = 'c1 r1 41 meatball2 rice1';
  const noa = 'c2 r1 43 meatball1 pasta1';
  const noaReplaced = 'c2 r1 43 meatball1 pasta1~';
  const yoav = 'c3 r1 44 refused';
  const baseTotals = ['meatball 3', 'rice 1', 'pasta 1'];

  Future<void> expectKitchen(List<String> r, List<String> t) async {
    final s = await summary();
    expect(rows(s), r);
    expect(totals(s), t);
    expect(s.choseCount, 3);
    expect(s.pending.map((p) => p.child.id), ['c4', 'c5', 'c6']);
  }

  Future<void> anotherMeatball() =>
      k.chooseMore(m, 'c1', {'meatball': 1}, 12, 55);

  group('rows and totals', () {
    test('AC-5.12: replaced before serving', () async {
      await replace('c2', 'pasta', 'rice', before, 50);
      await expectKitchen(
        [dani, noaReplaced, yoav, '*c2 for pasta beforeServing 50 rice1'],
        ['meatball 3', 'rice 2 replacement 1'],
      );
    });

    test('AC-5.13: replaced after one bite', () async {
      await replace('c2', 'pasta', 'rice', bite, 50);
      await expectKitchen(
        [dani, noaReplaced, yoav, '*c2 for pasta afterOneBite 50 rice1'],
        ['meatball 3', 'rice 2 replacement 1', 'pasta 1'],
      );
    });

    test('AC-5.24: round 2, before serving: no highlight, same time', () async {
      await anotherMeatball();
      await replace('c1', 'meatball', 'pasta', before, 58, round: 2);
      await expectKitchen(
        [
          dani,
          noa,
          yoav,
          'c1 r2 55 meatball1~',
          '*c1 for meatball beforeServing 58 pasta1',
        ],
        ['meatball 3', 'rice 1', 'pasta 2 replacement 1'],
      );
    });

    test('round 2, after one bite: still counted as an extra', () async {
      await anotherMeatball();
      await replace('c1', 'meatball', 'pasta', bite, 58, round: 2);
      await expectKitchen(
        [
          dani,
          noa,
          yoav,
          'c1 r2 55 meatball1~',
          '*c1 for meatball afterOneBite 58 pasta1',
        ],
        ['meatball 4 extra 1', 'rice 1', 'pasta 2 replacement 1'],
      );
    });

    test('round 2 with only some foods replaced stays highlighted', () async {
      await k.chooseMore(m, 'c1', {'meatball': 1, 'bread': 1}, 12, 55);
      await replace('c1', 'meatball', 'pasta', before, 58, round: 2);
      expect(rows(await summary())[3], '*c1 r2 55 bread1 meatball1~');
    });

    test('AC-5.25: a replacement of a replacement, then undo', () async {
      await replace('c2', 'pasta', 'rice', before, 50);
      final bread = await replace('c2', 'rice', 'bread', bite, 54);
      await expectKitchen(
        [
          dani,
          noaReplaced,
          yoav,
          'c2 for pasta beforeServing 50 rice1~',
          '*c2 for rice afterOneBite 54 bread1',
        ],
        ['bread 1 replacement 1', 'meatball 3', 'rice 2 replacement 1'],
      );
      // Only the last one is undone.
      expect(await m.undoReplacement(bread), isTrue);
      await expectKitchen(
        [dani, noaReplaced, yoav, '*c2 for pasta beforeServing 50 rice1'],
        ['meatball 3', 'rice 2 replacement 1'],
      );
    });

    test('the same chain, both before serving', () async {
      await replace('c2', 'pasta', 'rice', before, 50);
      await replace('c2', 'rice', 'bread', before, 54);
      await expectKitchen(
        [
          dani,
          noaReplaced,
          yoav,
          'c2 for pasta beforeServing 50 rice1~',
          '*c2 for rice beforeServing 54 bread1',
        ],
        ['bread 1 replacement 1', 'meatball 3', 'rice 1'],
      );
    });

    test('AC-5.14: undo brings the kitchen back to the base state', () async {
      final rice = await replace('c2', 'pasta', 'rice', before, 50);
      await m.undoReplacement(rice);
      await expectKitchen([dani, noa, yoav], baseTotals);
    });

    test('AC-5.17: the same food twice for one child', () async {
      await replace('c1', 'meatball', 'rice', before, 50);
      expect(totals(await summary()), [
        'meatball 1',
        'rice 2 replacement 1',
        'pasta 1',
      ]);
    });

    test(
      'AC-5.26: a food both in an extra round and as a replacement',
      () async {
        await anotherMeatball();
        await replace('c2', 'pasta', 'meatball', before, 58);
        expect(totals(await summary()), [
          'meatball 5 extra 1 replacement 1',
          'rice 1',
        ]);
      },
    );

    test('NFR-5.4: the new food of a replacement is missing', () async {
      final rice = await replace('c2', 'pasta', 'rice', before, 50);
      await k.repo.updateSelections(removeIds: {rice});
      await expectKitchen([dani, noaReplaced, yoav], ['meatball 3', 'rice 1']);
    });
  });

  group('screens', () {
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

    String? eaten(WidgetTester tester, String text) => tester
        .widget<Semantics>(
          find
              .ancestor(
                of: find
                    .descendant(
                      of: label(text),
                      matching: find.byType(Container),
                    )
                    .first,
                matching: find.byType(Semantics),
              )
              .first,
        )
        .properties
        .value;

    testWidgets('AC-5.12, AC-5.24, AC-5.26: what the kitchen sees', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await anotherMeatball();
        await replace('c2', 'pasta', 'meatball', before, 57);
        await replace('c1', 'meatball', 'rice', bite, 58, round: 2);
      });
      await openKitchen(tester);

      const original = 'נועה: קציצה, פסטה (הוחלף), סבב 1 · 12:43';
      const round2 = 'דני: קציצה (הוחלף), סבב 2 · 12:55';
      const noaNew = 'נועה: קציצה, במקום פסטה · הוחלף לפני הגשה, החלפה · 12:57';
      const daniNew =
          'דני: אורז, במקום קציצה · נאכל ביס אחד והוחלף, החלפה · 12:58';
      final ys = [
        for (final t in [original, round2, noaNew, daniNew])
          tester.getCenter(label(t)).dy,
      ];
      expect(ys, [...ys]..sort());
      for (final (text, width) in [
        (original, 1.0),
        (round2, 1.0),
        (noaNew, 2.0),
        (daniNew, 2.0),
      ]) {
        expect(borderOf(tester, text), width, reason: text);
      }

      // Crossed out, only the replaced food.
      final crossed = <String>[];
      tester
          .widget<Text>(find.text('קציצה, פסטה (הוחלף)'))
          .textSpan!
          .visitChildren((s) {
            if (s.style?.decoration == TextDecoration.lineThrough) {
              crossed.add((s as TextSpan).text!);
            }
            return true;
          });
      expect(crossed, ['פסטה']);

      // Two small lines of their own.
      expect(
        label('להכנה: קציצה ×5, מזה בסבב נוסף ×1, מזה בהחלפה ×1'),
        findsOneWidget,
      );
      expect(find.text('מזה בסבב נוסף \u2066×1\u2069'), findsOneWidget);
      expect(find.text('מזה בהחלפה \u2066×1\u2069'), findsNWidgets(2));
      expect(find.text('צהריים · 3 מתוך 6 בחרו'), findsOneWidget);
      expect(find.textContaining('נאכל:'), findsNothing); // an open meal
    });

    testWidgets('AC-5.20, AC-5.30: amounts only in a closed meal', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final rice = await replace('c2', 'pasta', 'rice', before, 50);
        await m.tapAmount(rice, AmountEaten.all);
        await m.tapAmount(
          m.platesOf('c1').single.items.first.selection.id,
          AmountEaten.half,
        );
      });
      await openKitchen(tester);
      expect(find.textContaining('נאכל:'), findsNothing);

      k.at(13, 5);
      await m.closeMeal();
      await openKitchen(tester);
      await tester.tap(find.text('צהריים · נסגרה 13:05'));
      await tester.pumpAndSettle();
      for (final (row, text) in [
        ('דני: קציצה ×2, אורז, סבב 1 · 12:41', 'נאכל: קציצה חצי, אורז לא תועד'),
        ('נועה: קציצה, פסטה (הוחלף), סבב 1 · 12:43', 'נאכל: קציצה לא תועד'),
        (
          'נועה: אורז, במקום פסטה · הוחלף לפני הגשה, החלפה · 12:50',
          'נאכל: אורז הכול',
        ),
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
        expect(eaten(tester, row), text);
      }
      expect(eaten(tester, 'יואב: לא רוצה לאכול, סבב 1 · 12:44'), isNull);
    });

    testWidgets('AC-5.19: the close dialog names who is not documented', (
      tester,
    ) async {
      Future<void> openDialog() async {
        await openStoredLunch(tester);
        await tester.tap(find.text('סגירת ארוחה'));
        await tester.pumpAndSettle();
      }

      await openDialog();
      expect(find.text('לא תועד כמה אכלו: דני, נועה.'), findsOneWidget);
      expect(find.textContaining('3 ילדים עוד לא בחרו'), findsOneWidget);

      // Replaced foods need no mark.
      late final String rice;
      await tester.runAsync(() async {
        for (final id in ['c1', 'c2']) {
          for (final i in m.platesOf(id).single.items) {
            if (i.selection.foodId != 'pasta') {
              await m.tapAmount(i.selection.id, AmountEaten.all);
            }
          }
        }
        rice = await replace('c2', 'pasta', 'rice', before, 50);
      });
      await openDialog();
      expect(find.text('לא תועד כמה אכלו: נועה.'), findsOneWidget);
      await tester.runAsync(() => m.tapAmount(rice, AmountEaten.none));
      await openDialog();
      expect(find.textContaining('לא תועד'), findsNothing);

      await tester.tap(find.text('סגור ארוחה'));
      await tester.pumpAndSettle();
      expect(
        (await k.repo.loadSessionsOn(m.session!.date)).single.isOpen,
        isFalse,
      );
    });
  });
}
