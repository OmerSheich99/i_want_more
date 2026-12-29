import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/features/meal/meal_controller.dart';
import 'package:i_want_more/features/meal/widgets/select_button.dart';
import 'package:i_want_more/models/handwash_step.dart';
import 'package:i_want_more/models/selection.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_driver.dart';
import '../../helpers/kindergarten.dart';

/// PRD F5 on S03 and S06, from the base state: Dani (c1) and Noa (c2) chose,
/// Yoav (c3) refused, Maya (c4) is at the meal, Itay and Shira wait. The app
/// uses the clock of [k], so no test waits for real time.
void main() {
  late Kindergarten k;
  late MealController before;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    k = await Kindergarten.create(day: DateTime.now());
    before = await k.baseState();
  });

  const document = 'תיעוד';
  const finish = 'סיום אכילה ← שטיפת ידיים';
  final reminder = find.textContaining('עוד לא תועד כמה');
  final washing = find.text('שלב 1 מתוך 5');
  final done = find.byIcon(Icons.check);

  Future<void> open(WidgetTester tester, {Size? size}) async {
    await openStoredLunch(
      tester,
      size: size ?? const Size(1280, 800),
      clock: () => k.now,
    );
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder inCard(String childId, Finder f) =>
      find.descendant(of: find.byKey(ValueKey(childId)), matching: f);

  Future<void> openChild(WidgetTester tester, String childId) =>
      tap(tester, inCard(childId, find.text(document)));

  Finder row(String childId, String foodId, {int round = 1}) => find.byKey(
    ValueKey('item_${before.session!.id}_${childId}_r${round}_$foodId'),
  );
  Finder inRow(Finder row, String text) =>
      find.descendant(of: row, matching: find.text(text));

  /// Labels of the marked amounts in [row].
  List<String> marked(WidgetTester tester, Finder row) => [
    for (final b in tester.widgetList<SelectButton>(
      find.descendant(of: row, matching: find.byType(SelectButton)),
    ))
      if (b.selected) b.label,
  ];

  Future<void> markAll(WidgetTester tester, String childId) async {
    await openChild(tester, childId);
    for (final b in find.text('הכול').evaluate().toList()) {
      await tester.tap(find.byWidget(b.widget));
    }
    await tap(tester, find.byType(BackButton));
  }

  testWidgets('AC-5.1: "document" only for children with a plate', (
    tester,
  ) async {
    await open(tester);
    for (final (id, shown) in [
      ('c1', true),
      ('c2', true),
      ('c3', false),
      ('c4', false),
      ('c5', false),
      ('c6', false),
    ]) {
      expect(
        inCard(id, find.text(document)),
        shown ? findsOneWidget : findsNothing,
        reason: id,
      );
    }
    // Also in an open extra round, where the card itself opens the board.
    await tap(tester, inCard('c1', find.text('עוד צלחת')));
    await leaveBoard(tester);
    await openChild(tester, 'c1');
    expect(find.text('דני · צהריים'), findsOneWidget);
    expect(find.textContaining('סבב 2'), findsNothing);
  });

  testWidgets('AC-5.2: foods by round, not documented yet', (tester) async {
    await k.chooseMore(before, 'c1', {'meatball': 1}, 12, 55);
    await open(tester);
    await openChild(tester, 'c1');
    expect(find.text('דני · צהריים'), findsOneWidget);
    expect(find.text('סבב 1 · 12:41'), findsOneWidget);
    expect(find.text('סבב 2 · 12:55'), findsOneWidget);
    expect(
      inRow(row('c1', 'meatball'), 'קציצה \u2066×2\u2069'),
      findsOneWidget,
    );
    expect(inRow(row('c1', 'rice'), 'אורז'), findsOneWidget);
    expect(inRow(row('c1', 'meatball', round: 2), 'קציצה'), findsOneWidget);
    expect(find.text('לא תועד'), findsNWidgets(3));
    await tap(tester, find.byType(BackButton));
    expect(find.byKey(const ValueKey('c1')), findsOneWidget);
  });

  testWidgets('AC-5.3, AC-5.4, AC-5.23: one tap marks and is kept', (
    tester,
  ) async {
    await open(tester);
    await openChild(tester, 'c1');
    final meatball = row('c1', 'meatball');
    await tap(tester, inRow(meatball, 'חצי'));
    await tap(tester, inRow(meatball, 'חצי')); // a double tap
    await tap(tester, inRow(row('c1', 'rice'), 'הכול'));
    expect(marked(tester, meatball), ['חצי']);
    expect(marked(tester, row('c1', 'rice')), ['הכול']);
    expect(find.text('לא תועד'), findsNothing);

    await open(tester); // a new app on the same stored data
    await openChild(tester, 'c1');
    expect(marked(tester, meatball), ['חצי']);
    expect(marked(tester, row('c1', 'rice')), ['הכול']);

    await tap(tester, inRow(meatball, 'מעט'));
    expect(marked(tester, meatball), ['מעט']);
    k.now = k.now.add(const Duration(seconds: 1));
    await tap(tester, inRow(meatball, 'מעט'));
    expect(marked(tester, meatball), isEmpty);
    expect(inRow(meatball, 'לא תועד'), findsOneWidget);
  });

  testWidgets('AC-5.5: the reminder, and both ways on', (tester) async {
    await open(tester);
    await openChild(tester, 'c1');
    await tap(tester, inRow(row('c1', 'meatball'), 'חצי'));
    await tap(tester, find.byType(BackButton));

    await tap(tester, inCard('c1', find.text(finish)));
    expect(find.text('עוד לא תועד כמה נאכל · דני'), findsOneWidget);
    await tap(tester, find.text('לתעד עכשיו'));
    expect(find.text('דני · צהריים'), findsOneWidget);
    await tap(tester, find.byType(BackButton));

    // Dismissed: nothing happens.
    await tap(tester, inCard('c1', find.text(finish)));
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(reminder, findsNothing);
    expect(washing, findsNothing);

    await tap(tester, inCard('c1', find.text(finish)));
    await tap(tester, find.text('להמשיך בלי תיעוד'));
    expect(washing, findsOneWidget);
  });

  testWidgets('AC-5.6: all documented: ✓ and no reminder; a new round needs '
      'documenting again', (tester) async {
    await open(tester);
    expect(done, findsNothing);
    await markAll(tester, 'c1');
    expect(inCard('c1', done), findsOneWidget);
    expect(done, findsOneWidget);

    await tap(tester, inCard('c1', find.text('עוד צלחת')));
    await tap(tester, find.byKey(const ValueKey('food_rice')));
    await tap(tester, find.text('סיימתי'));
    expect(done, findsNothing);

    await markAll(tester, 'c2');
    await tap(tester, inCard('c2', find.text(finish)));
    expect(washing, findsOneWidget);
  });

  for (final id in ['c3', 'c4']) {
    testWidgets('AC-5.7: no reminder without a plate ($id)', (tester) async {
      await open(tester);
      await tap(tester, inCard(id, find.text(finish)));
      expect(reminder, findsNothing);
      expect(washing, findsOneWidget);
    });
  }

  testWidgets('AC-5.8: a child who is done can still be documented', (
    tester,
  ) async {
    await before.completeHandwash('c1', HandwashPhase.after);
    await open(tester);
    await openChild(tester, 'c1');
    await tap(tester, inRow(row('c1', 'rice'), 'מעט'));
    await tap(tester, find.byType(BackButton));
    expect(inCard('c1', find.text('סיים')), findsOneWidget);
    final saved = await k.repo.loadSelections(before.session!.id);
    expect(saved.singleWhere((s) => s.amountEaten != null).foodId, 'rice');
  });

  testWidgets('AC-5.29: unreadable foods', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(LocalMealRepository.selectionsKey, 'not json');
    await open(tester);
    expect(done, findsNothing);
    await openChild(tester, 'c1');
    expect(find.text('אין פירוט'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    await tap(tester, inCard('c1', find.text(finish)));
    expect(washing, findsOneWidget);
  });

  // NFR-5.2. The test font is wider than the real one; real sizes are also
  // checked on a device.
  for (final size in [const Size(2400, 600), const Size(1280, 800)]) {
    testWidgets('NFR-5.2: the corner button on the card ($size)', (
      tester,
    ) async {
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
      await open(tester, size: size);
      Rect button(String id, String text) => tester.getRect(
        find.ancestor(
          of: inCard(id, find.text(text)),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );
      final corner = button('c1', document);
      expect(corner.height, greaterThanOrEqualTo(48));
      expect(corner.width, greaterThanOrEqualTo(48));
      for (final other in [
        tester.getRect(inCard('c1', find.text('דני'))),
        tester.getRect(inCard('c1', find.text('בחר'))),
        button('c1', 'עוד צלחת'),
        button('c1', finish),
      ]) {
        expect(corner.overlaps(other), isFalse, reason: '$corner $other');
      }
      // Yoav has two buttons and no corner button: the same sizes and places.
      final dy = tester.getRect(find.byKey(const ValueKey('c3'))).top;
      final top = tester.getRect(find.byKey(const ValueKey('c1'))).top;
      final a = button('c1', finish), b = button('c3', finish);
      expect(a.height, moreOrLessEquals(b.height, epsilon: 0.01));
      expect(a.width, moreOrLessEquals(b.width, epsilon: 0.01));
      expect(a.top - top, moreOrLessEquals(b.top - dy, epsilon: 0.5));
    });
  }

  testWidgets('NFR-5.2: amounts are at least 48x48 dp', (tester) async {
    await open(tester, size: const Size(960, 600));
    await openChild(tester, 'c1');
    for (final a in AmountEaten.values) {
      final size = tester.getSize(
        find.ancestor(
          of: inRow(row('c1', 'rice'), a.labelHe),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    }
  });
}
