import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/features/meal/meal_controller.dart';
import 'package:i_want_more/features/meal/widgets/select_button.dart';
import 'package:i_want_more/models/handwash_step.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:i_want_more/models/selection.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_driver.dart';
import '../../helpers/kindergarten.dart';

/// PRD F5: the replacement dialog and "undo" on S06. The clock is moved by
/// hand together with the test timers, so no test waits for real time.
void main() {
  late Kindergarten k;
  late MealController before;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    k = await Kindergarten.create(day: DateTime.now());
    before = await k.baseState();
    k.at(12, 50);
  });

  const beforeServing = 'הוחלף לפני הגשה';
  const undo = 'ביטול החלפה';
  final undoButton = find.text(undo);

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> openChild(
    WidgetTester tester,
    String childId, {
    Size size = const Size(1280, 800),
  }) async {
    await openStoredLunch(tester, size: size, clock: () => k.now);
    await tap(
      tester,
      find.descendant(
        of: find.byKey(ValueKey(childId)),
        matching: find.text('תיעוד'),
      ),
    );
  }

  /// Moves the clock and the screen's timers together.
  Future<void> pass(WidgetTester tester, Duration d) async {
    k.now = k.now.add(d);
    await tester.pump(d);
    await tester.pumpAndSettle();
  }

  Finder row(String childId, String idEnd) =>
      find.byKey(ValueKey('item_${before.session!.id}_${childId}_r1_$idEnd'));
  Finder inRow(Finder row, String text) =>
      find.descendant(of: row, matching: find.text(text));
  final dialog = find.byType(AlertDialog);
  Finder option(String label) => find.descendant(
    of: dialog,
    matching: find.widgetWithText(SelectButton, label),
  );
  bool canConfirm(WidgetTester tester) =>
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'אישור'))
          .onPressed !=
      null;

  Future<void> replace(
    WidgetTester tester,
    Finder row,
    String food, {
    String reason = beforeServing,
  }) async {
    await tap(tester, inRow(row, 'החלפה'));
    await tap(tester, option(reason));
    await tap(tester, option(food));
    await tap(tester, find.text('אישור'));
  }

  Future<List<Selection>> saved(String childId) async => [
    for (final s in await k.repo.loadSelections(before.session!.id))
      if (s.childId == childId) s,
  ];

  testWidgets('AC-5.9: the dialog: foods, reason and food are required', (
    tester,
  ) async {
    await openChild(tester, 'c2');
    await tap(tester, inRow(row('c2', 'pasta'), 'החלפה'));
    expect(find.text('במקום פסטה'), findsOneWidget);
    expect(
      tester
          .widgetList<SelectButton>(
            find.descendant(of: dialog, matching: find.byType(SelectButton)),
          )
          .map((b) => b.label),
      [
        beforeServing,
        'נאכל ביס אחד והוחלף',
        'לחם',
        'קציצה',
        'אורז',
        'מלפפון',
        '×1',
        '×2',
        '×3',
      ],
    );
    expect(canConfirm(tester), isFalse);
    await tap(tester, option('אורז'));
    expect(canConfirm(tester), isFalse);
    await tap(tester, option(beforeServing));
    expect(canConfirm(tester), isTrue);

    await tap(tester, find.text('ביטול'));
    expect(dialog, findsNothing);
    expect(await saved('c2'), hasLength(2));
  });

  testWidgets('AC-5.10: breakfast offers only its own foods', (tester) async {
    final m = k.meal();
    await m.openMeal(MealType.breakfast);
    await k.choose(m, 'c3', {'bread': 1}, 8, 30); // no egg on Yoav's board
    await openStoredLunch(tester, clock: () => k.now);
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('בוקר'));
    await tap(tester, find.text('תיעוד'));
    await tap(tester, find.text('החלפה'));
    for (final (food, shown) in [
      ('גבינה', true),
      ('מלפפון', true),
      ('ביצה', false),
      ('לחם', false),
      ('אורז', false),
    ]) {
      expect(option(food), shown ? findsOneWidget : findsNothing, reason: food);
    }
  });

  testWidgets('AC-5.11, AC-5.18: the replaced food stays, crossed out', (
    tester,
  ) async {
    await openChild(tester, 'c2');
    await tap(tester, inRow(row('c2', 'pasta'), 'החלפה'));
    await tap(tester, option(beforeServing));
    await tap(tester, option('אורז'));
    await tap(tester, option('×2'));
    await tap(tester, find.text('אישור'));

    final pasta = row('c2', 'pasta'), rice = row('c2', 'pasta_x');
    expect(
      tester.widget<Text>(inRow(pasta, 'פסטה')).style!.decoration,
      TextDecoration.lineThrough,
    );
    expect(inRow(pasta, 'הוחלף לפני הגשה · 12:50'), findsOneWidget);
    expect(
      find.descendant(of: pasta, matching: find.byType(SelectButton)),
      findsNothing,
    );
    expect(inRow(pasta, 'החלפה'), findsNothing);
    expect(inRow(rice, 'אורז \u2066×2\u2069'), findsOneWidget);
    expect(inRow(rice, 'במקום פסטה · לא תועד'), findsOneWidget);
    expect(
      tester.getTopLeft(rice).dy,
      greaterThan(tester.getTopLeft(pasta).dy),
    );
    expect(find.text('סבב 1 · 12:43'), findsOneWidget);
    expect((await saved('c2')).map((s) => (s.foodId, s.quantity, s.status)), [
      ('meatball', 1, SelectionStatus.selected),
      ('pasta', 1, SelectionStatus.replaced),
      ('rice', 2, SelectionStatus.selected),
    ]);

    await tap(tester, inRow(rice, 'הכול'));
    await tap(tester, inRow(row('c2', 'meatball'), 'חצי'));
    await tap(tester, find.byType(BackButton));
    final noa = find.byKey(const ValueKey('c2'));
    expect(
      find.descendant(of: noa, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
    await tap(tester, inRow(noa, 'סיום אכילה ← שטיפת ידיים'));
    expect(find.text('שלב 1 מתוך 5'), findsOneWidget);
  });

  testWidgets('AC-5.14: undo after leaving the screen, and after a restart', (
    tester,
  ) async {
    await openChild(tester, 'c2');
    await tap(tester, inRow(row('c2', 'pasta'), 'מעט'));
    await replace(tester, row('c2', 'pasta'), 'אורז');
    await tap(tester, find.byType(BackButton));
    await pass(tester, const Duration(seconds: 40));
    await openChild(tester, 'c2'); // a new app on the same stored data
    await tap(tester, undoButton);
    expect(row('c2', 'pasta_x'), findsNothing);
    final marks = tester.widgetList<SelectButton>(
      find.descendant(
        of: row('c2', 'pasta'),
        matching: find.byType(SelectButton),
      ),
    );
    expect(marks.where((b) => b.selected).single.label, 'מעט');
    expect(await saved('c2'), hasLength(2));
  });

  testWidgets('AC-5.15: undo disappears by itself after 60 seconds', (
    tester,
  ) async {
    await openChild(tester, 'c2');
    await replace(tester, row('c2', 'pasta'), 'אורז');
    final rice = row('c2', 'pasta_x');
    final half = tester.getRect(inRow(rice, 'חצי'));
    await pass(tester, const Duration(seconds: 59));
    expect(undoButton, findsOneWidget);
    await pass(tester, const Duration(seconds: 1));
    expect(undoButton, findsNothing);
    expect(rice, findsOneWidget);
    expect(tester.getRect(inRow(rice, 'חצי')), half); // nothing moved
    await openChild(tester, 'c2');
    expect(undoButton, findsNothing);
    expect(await saved('c2'), hasLength(3));
  });

  testWidgets('AC-5.15: checked again on return from the background', (
    tester,
  ) async {
    await openChild(tester, 'c2');
    await replace(tester, row('c2', 'pasta'), 'אורז');
    k.now = k.now.add(const Duration(minutes: 5)); // the timer stood still
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(undoButton, findsNothing);
  });

  testWidgets('AC-5.28: no undo when the clock was moved back', (tester) async {
    await openChild(tester, 'c2');
    await replace(tester, row('c2', 'pasta'), 'אורז');
    k.at(11, 50);
    await openChild(tester, 'c2');
    expect(undoButton, findsNothing);
    expect(row('c2', 'pasta_x'), findsOneWidget);
  });

  testWidgets('AC-5.16: a replacement of a replacement', (tester) async {
    await openChild(tester, 'c2');
    await replace(tester, row('c2', 'pasta'), 'אורז');
    await pass(tester, const Duration(seconds: 5));
    await replace(tester, row('c2', 'pasta_x'), 'לחם');
    final bread = row('c2', 'pasta_x_x');
    expect(inRow(bread, 'במקום אורז · לא תועד'), findsOneWidget);
    expect(find.textContaining('הוחלף לפני הגשה'), findsNWidgets(2));
    expect(undoButton, findsOneWidget);
    await tap(tester, inRow(bread, undo));
    expect(bread, findsNothing);
    expect(inRow(row('c2', 'pasta_x'), 'במקום פסטה · לא תועד'), findsOneWidget);
  });

  testWidgets('AC-5.17: the same food twice is marked separately', (
    tester,
  ) async {
    await openChild(tester, 'c1');
    await replace(tester, row('c1', 'meatball'), 'אורז');
    await tap(tester, inRow(row('c1', 'meatball_x'), 'חצי'));
    expect(inRow(row('c1', 'rice'), 'לא תועד'), findsOneWidget);
    expect((await saved('c1')).map((s) => (s.foodId, s.amountEaten)), [
      ('meatball', null),
      ('rice', null),
      ('rice', AmountEaten.half),
    ]);
  });

  testWidgets('AC-5.22: a double tap on "confirm" replaces once', (
    tester,
  ) async {
    await openChild(tester, 'c2');
    await tap(tester, inRow(row('c2', 'pasta'), 'החלפה'));
    await tap(tester, option(beforeServing));
    await tap(tester, option('אורז'));
    // Called directly: the Navigator drops ordinary touches after a pop, but
    // not other ways of pressing, such as an accessibility service.
    final confirm = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'אישור'))
        .onPressed!;
    confirm();
    confirm();
    await tester.pumpAndSettle();
    expect(find.text('נועה · צהריים'), findsOneWidget); // S06 is still open
    expect(await saved('c2'), hasLength(3));
  });

  testWidgets('AC-5.27: a child who is done stays done', (tester) async {
    await before.completeHandwash('c1', HandwashPhase.after);
    await openChild(tester, 'c1');
    await replace(tester, row('c1', 'rice'), 'לחם');
    expect((await saved('c1')).last.foodId, 'bread');
    await tap(tester, find.byType(BackButton));
    expect(inRow(find.byKey(const ValueKey('c1')), 'סיים'), findsOneWidget);
  });

  testWidgets('NFR-5.2, NFR-5.3: button sizes, "replace" away from amounts', (
    tester,
  ) async {
    await openChild(tester, 'c2', size: const Size(960, 600));
    await replace(tester, row('c2', 'pasta'), 'אורז');
    final rice = row('c2', 'pasta_x');
    Rect button(String text) => tester.getRect(
      find.ancestor(
        of: inRow(rice, text),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    for (final text in [undo, 'החלפה']) {
      expect(button(text).height, greaterThanOrEqualTo(48));
      expect(button(text).width, greaterThanOrEqualTo(48));
    }
    // RTL: the amounts are on the right, "replace" at the left end.
    expect(
      button('הכול').left - button('החלפה').right,
      greaterThanOrEqualTo(48),
    );
    await tap(tester, inRow(rice, 'החלפה'));
    for (final e in find.byType(SelectButton).evaluate()) {
      if (find
          .descendant(of: dialog, matching: find.byWidget(e.widget))
          .evaluate()
          .isEmpty) {
        continue;
      }
      expect(e.size!.height, greaterThanOrEqualTo(48));
      expect(e.size!.width, greaterThanOrEqualTo(48));
    }
  });
}
