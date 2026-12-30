import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/features/choice_board/widgets/food_tile.dart';
import 'package:i_want_more/features/handwash/handwash_screen.dart';
import 'package:i_want_more/models/selection.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_driver.dart';
import '../../helpers/kindergarten.dart';

/// PRD F4 on S03 and S05, from the base state: Dani (c1) and Noa (c2) chose,
/// Yoav (c3) refused, Maya (c4) is at the meal, Itay and Shira wait.
void main() {
  late Kindergarten k;
  late String sessionId;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    k = await Kindergarten.create(day: DateTime.now());
    sessionId = (await k.baseState()).session!.id;
  });

  Finder inCard(String childId, String text) => find.descendant(
    of: find.byKey(ValueKey(childId)),
    matching: find.text(text),
  );
  Finder tile(String foodId) => find.byKey(ValueKey('food_$foodId'));

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> anotherPlate(WidgetTester tester, String childId) =>
      tap(tester, inCard(childId, 'עוד צלחת'));

  Future<List<Selection>> saved(String childId) async => [
    for (final s in await k.repo.loadSelections(sessionId))
      if (s.childId == childId) s,
  ];

  const finish = 'סיום אכילה ← שטיפת ידיים';

  testWidgets('AC-4.1: which button each child gets', (tester) async {
    await openStoredLunch(tester);
    for (final (id, another, choose, after) in [
      ('c1', true, false, true),
      ('c2', true, false, true),
      ('c3', false, true, true),
      ('c4', false, false, true),
      ('c5', false, false, false),
      ('c6', false, false, false),
    ]) {
      Matcher shown(bool yes) => yes ? findsOneWidget : findsNothing;
      expect(inCard(id, 'עוד צלחת'), shown(another), reason: id);
      expect(inCard(id, 'בחירת צלחת'), shown(choose), reason: id);
      expect(inCard(id, finish), shown(after), reason: id);
    }
  });

  testWidgets('AC-4.2: the same board opens, no washing, empty plate', (
    tester,
  ) async {
    await openStoredLunch(tester);
    await anotherPlate(tester, 'c1');
    expect(choiceBoard, findsOneWidget);
    expect(find.text('שלב 1 מתוך 5'), findsNothing);
    for (final id in ['bread', 'meatball', 'rice', 'pasta', 'cucumber']) {
      expect(tile(id), findsOneWidget, reason: id);
    }
    expect(find.byType(EmptySlot), findsNWidgets(4));
    expect(find.bySemanticsLabel(RegExp('^בצלחת')), findsNothing);
  });

  testWidgets('AC-4.3: "done" saves round 2 and shows its number', (
    tester,
  ) async {
    await openStoredLunch(tester);
    await anotherPlate(tester, 'c1');
    await tap(tester, tile('meatball'));
    await tap(tester, find.text('סיימתי'));
    expect(inCard('c1', 'בחר · סבב 2'), findsOneWidget);
    expect(inCard('c1', 'עוד צלחת'), findsOneWidget);
    expect(inCard('c2', 'בחר'), findsOneWidget);
    expect(
      [for (final s in await saved('c1')) (s.round, s.foodId, s.quantity)],
      [(1, 'meatball', 2), (1, 'rice', 1), (2, 'meatball', 1)],
    );
  });

  testWidgets('AC-4.7 / AC-4.8: an empty plate ends the round, saves nothing', (
    tester,
  ) async {
    await openStoredLunch(tester);
    await anotherPlate(tester, 'c1');
    await tap(tester, find.text('סיימתי'));
    expect(find.text('הצלחת ריקה'), findsOneWidget);
    expect(find.text('לסיים בלי עוד צלחת?'), findsOneWidget);

    await tap(tester, find.text('חזרה ללוח'));
    expect(find.text('הצלחת ריקה'), findsNothing);
    expect(choiceBoard, findsOneWidget);

    await tap(tester, find.text('סיימתי'));
    await tap(tester, find.text('כן, לסיים'));
    expect(inCard('c1', 'בחר'), findsOneWidget);
    expect(inCard('c1', 'עוד צלחת'), findsOneWidget);
    expect(await saved('c1'), hasLength(2));
  });

  testWidgets('cancelling round 3 shows round 2 again (FR-4.5)', (
    tester,
  ) async {
    await openStoredLunch(tester);
    await anotherPlate(tester, 'c1');
    await tap(tester, tile('meatball'));
    await tap(tester, find.text('סיימתי'));
    await anotherPlate(tester, 'c1');
    await tap(tester, find.text('סיימתי'));
    await tap(tester, find.text('כן, לסיים'));
    expect(inCard('c1', 'בחר · סבב 2'), findsOneWidget);
  });

  testWidgets('AC-4.9: staff exit keeps the round; the card reopens it', (
    tester,
  ) async {
    final tts = await openStoredLunch(tester);
    await anotherPlate(tester, 'c1');
    await tap(tester, tile('rice'));
    await leaveBoard(tester);
    expect(inCard('c1', 'בסבב נוסף'), findsOneWidget);
    expect(inCard('c1', 'עוד צלחת'), findsNothing);
    expect(inCard('c1', finish), findsOneWidget);
    expect(await saved('c1'), hasLength(2));

    tts.spoken.clear();
    await tap(tester, find.text('דני'));
    expect(choiceBoard, findsOneWidget);
    expect(tts.spoken, isEmpty); // reopening is silent
    expect(find.bySemanticsLabel(RegExp('^בצלחת')), findsNothing);
    await tap(tester, tile('rice'));
    await tap(tester, find.text('סיימתי'));
    expect(inCard('c1', 'בחר · סבב 2'), findsOneWidget);
  });

  testWidgets('AC-4.10: "finished eating" drops the open round; leaving the '
      'washing midway keeps it', (tester) async {
    await openStoredLunch(tester);
    await anotherPlate(tester, 'c1');
    await leaveBoard(tester);

    // Round 1 is not documented, so the F5 reminder comes first (FR-5.5).
    const goOn = 'להמשיך בלי תיעוד';
    await tap(tester, inCard('c1', finish));
    await tap(tester, find.text(goOn));
    await holdStaffButton(tester);
    await tap(tester, find.text('חזרה לרשימה'));
    expect(inCard('c1', 'בסבב נוסף'), findsOneWidget);

    await tap(tester, inCard('c1', finish));
    await tap(tester, find.text(goOn));
    await washToBoard(tester); // all 5 steps; "after" returns to S03
    expect(inCard('c1', 'סיים'), findsOneWidget);
    expect(inCard('c1', 'עוד צלחת'), findsNothing);
    expect((await saved('c1')).map((s) => s.round), [1, 1]);
  });

  testWidgets('AC-4.17: a double tap opens one round and one board', (
    tester,
  ) async {
    final tts = await openStoredLunch(tester);
    final button = inCard('c1', 'עוד צלחת');
    await tester.tap(button);
    await tester.tap(button, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(tts.spoken, ['עוד צלחת']);
    await leaveBoard(tester);
    expect(choiceBoard, findsNothing); // no second board underneath
    expect((await k.repo.loadProgress(sessionId)).last.round, 2);
  });

  testWidgets('two children\'s buttons at once open a round for the first '
      'child only', (tester) async {
    final tts = await openStoredLunch(tester);
    // Called directly: the Navigator drops ordinary touches after a push, but
    // not other ways of pressing, such as an accessibility service.
    VoidCallback press(String childId) => tester
        .widget<ButtonStyleButton>(
          find.ancestor(
            of: inCard(childId, 'עוד צלחת'),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          ),
        )
        .onPressed!;
    final dani = press('c1');
    final noa = press('c2');
    dani();
    noa();
    await tester.pumpAndSettle();
    expect(tts.spoken, ['עוד צלחת']);
    await leaveBoard(tester);
    expect(choiceBoard, findsNothing);
    expect(inCard('c1', 'בסבב נוסף'), findsOneWidget);
    expect(inCard('c2', 'בחר'), findsOneWidget);
    expect(inCard('c2', 'עוד צלחת'), findsOneWidget);
  });

  testWidgets('a double tap on "choose a plate" opens one board', (
    tester,
  ) async {
    await openStoredLunch(tester);
    final button = inCard('c3', 'בחירת צלחת');
    await tester.tap(button);
    await tester.tap(button, warnIfMissed: false);
    await tester.pumpAndSettle();
    await leaveBoard(tester);
    expect(choiceBoard, findsNothing);
  });

  testWidgets('AC-4.18: a double "done" saves round 2 once', (tester) async {
    await openStoredLunch(tester);
    await anotherPlate(tester, 'c1');
    await tap(tester, tile('meatball'));
    await tester.tap(find.text('סיימתי'));
    await tester.tap(find.text('סיימתי'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('c1')), findsOneWidget); // still on S03
    expect(await saved('c1'), hasLength(3));
  });

  testWidgets('AC-4.11: a child who refused chooses a first plate, silently', (
    tester,
  ) async {
    final tts = await openStoredLunch(tester);
    await tap(tester, inCard('c3', 'בחירת צלחת'));
    expect(choiceBoard, findsOneWidget);
    expect(tts.spoken, isEmpty);
    await tap(tester, tile('pasta'));
    await tap(tester, find.text('סיימתי'));
    expect(inCard('c3', 'בחר'), findsOneWidget);
    expect(inCard('c3', 'עוד צלחת'), findsOneWidget);
    expect(inCard('c3', 'בחירת צלחת'), findsNothing);
    expect((await saved('c3')).single.round, 1);
  });

  testWidgets('AC-4.21: leaving or an empty plate keeps the refusal', (
    tester,
  ) async {
    await openStoredLunch(tester);
    Future<Map<String, dynamic>> yoav() async =>
        (await k.repo.loadProgress(sessionId))
            .singleWhere((p) => p.childId == 'c3')
            .toJson();
    final before = await yoav();

    await tap(tester, inCard('c3', 'בחירת צלחת'));
    await tap(tester, tile('pasta'));
    await leaveBoard(tester);
    expect(inCard('c3', 'בחירת צלחת'), findsOneWidget);
    expect(await yoav(), before);

    await tap(tester, inCard('c3', 'בחירת צלחת'));
    await tap(tester, find.text('סיימתי'));
    expect(find.text("לשמור 'לא רוצה לאכול'?"), findsOneWidget);
    await tap(tester, find.text('כן, לשמור'));
    expect(inCard('c3', 'בחר'), findsOneWidget);
    expect(inCard('c3', 'בחירת צלחת'), findsOneWidget);
    expect(await yoav(), before);
    expect(await saved('c3'), isEmpty);
  });

  group('speech (FR-4.15)', () {
    /// Runs [leave], the tap that leaves a child screen. The old speech must
    /// stop at once, and speech started while the screen is still closing must
    /// not be cut off when it is disposed.
    Future<void> expectStopsOnLeaving(
      WidgetTester tester,
      FakeTts tts,
      Finder leave,
    ) async {
      await tts.speak('old');
      await tester.tap(leave);
      await tester.pump(); // the screen has only started to close
      await tester.pump(const Duration(milliseconds: 20));
      expect(tts.current, isNull);
      await tts.speak('new');
      await tester.pumpAndSettle();
      expect(tts.current, 'new');
    }

    testWidgets('AC-4.19: said once and not cut off when the board opens', (
      tester,
    ) async {
      final tts = await openStoredLunch(tester);
      await anotherPlate(tester, 'c1');
      expect(choiceBoard, findsOneWidget);
      expect(tts.spoken, ['עוד צלחת']);
      expect(tts.current, 'עוד צלחת');
    });

    testWidgets('board: done', (tester) async {
      final tts = await openStoredLunch(tester);
      await anotherPlate(tester, 'c1');
      await tap(tester, tile('rice'));
      await expectStopsOnLeaving(tester, tts, find.text('סיימתי'));
    });

    testWidgets('board: staff exit', (tester) async {
      final tts = await openStoredLunch(tester);
      await anotherPlate(tester, 'c1');
      await holdStaffButton(tester);
      await expectStopsOnLeaving(tester, tts, find.text('חזרה לרשימה'));
    });

    testWidgets('board: cancelled round', (tester) async {
      final tts = await openStoredLunch(tester);
      await anotherPlate(tester, 'c1');
      await tap(tester, find.text('סיימתי'));
      await expectStopsOnLeaving(tester, tts, find.text('כן, לסיים'));
    });

    testWidgets('board: "does not want to eat"', (tester) async {
      final tts = await openStoredLunch(tester);
      await tap(tester, find.text('מאיה'));
      await tap(tester, find.text('סיימתי'));
      await expectStopsOnLeaving(tester, tts, find.text('כן, לשמור'));
    });

    // "Before" washing (Itay) goes on to the board, "after" (Maya) to S03.
    for (final (phase, open) in [
      ('before', (WidgetTester t) => tap(t, find.text('איתי'))),
      ('after', (WidgetTester t) => tap(t, inCard('c4', finish))),
    ]) {
      testWidgets('handwashing $phase: done', (tester) async {
        final tts = await openStoredLunch(tester);
        await open(tester);
        for (var i = 0; i < 4; i++) {
          await tapNext(tester, 'הבא');
        }
        await expectStopsOnLeaving(tester, tts, find.text('סיימתי'));
        await tester.pump(HandwashScreen.tapLock);
      });

      testWidgets('handwashing $phase: skip', (tester) async {
        final tts = await openStoredLunch(tester);
        await open(tester);
        await holdStaffButton(tester);
        await expectStopsOnLeaving(tester, tts, find.text('דלג על השטיפה'));
      });

      testWidgets('handwashing $phase: staff exit', (tester) async {
        final tts = await openStoredLunch(tester);
        await open(tester);
        await holdStaffButton(tester);
        await expectStopsOnLeaving(tester, tts, find.text('חזרה לרשימה'));
      });
    }
  });

  // NFR-4.2. The test font is wider than the real one, so the window is wide
  // and only the height limits the card; real sizes are checked on a device.
  for (final height in [600.0, 800.0]) {
    testWidgets('NFR-4.2: buttons ≥ 48 dp, ≥ 8 dp apart ($height dp high)', (
      tester,
    ) async {
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
      await openStoredLunch(tester, size: Size(2400, height));
      Rect button(String text) => tester.getRect(
        find.ancestor(
          of: inCard('c1', text),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );
      final another = button('עוד צלחת');
      final after = button(finish);
      expect(another.height, greaterThanOrEqualTo(48));
      expect(after.height, greaterThanOrEqualTo(48));
      expect(after.top - another.bottom, greaterThanOrEqualTo(8));
    });
  }
}
