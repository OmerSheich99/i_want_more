import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_driver.dart';
import '../../helpers/kindergarten.dart';
import '../../helpers/menus.dart';

/// Starts the app on stored data and continues today's lunch (S03).
Future<void> openLunchChildren(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await setExampleMenus(DateTime.now());
  await tester.pumpWidget(
    IWantMoreApp(prefs: await SharedPreferences.getInstance(), tts: FakeTts()),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('ארוחה'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('צהריים'));
  await tester.pumpAndSettle();
}

Future<Kindergarten> today() => Kindergarten.create(day: DateTime.now());

final Finder closeButton = find.text('סגירת ארוחה');
final Finder mealTypeScreen = find.text('פרי');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('AC-3.8: the dialog names who did not choose; cancel keeps '
      'the meal open', (tester) async {
    await (await today()).baseState();
    await openLunchChildren(tester);

    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    expect(find.text('לסגור את ארוחת הצהריים?'), findsOneWidget);
    expect(
      find.textContaining('3 ילדים עוד לא בחרו: מאיה, איתי, שירה.'),
      findsOneWidget,
    );

    await tester.tap(find.text('ביטול'));
    await tester.pumpAndSettle();
    expect(find.text('לסגור את ארוחת הצהריים?'), findsNothing);
    expect(closeButton, findsOneWidget);
    expect(find.text('בחר'), findsNWidgets(3));
  });

  testWidgets('AC-4.16: the dialog also names who is in an extra round; '
      'only round 1 stays in the history', (tester) async {
    final k = await today();
    final meal = await k.baseState();
    meal.startExtraRound('c1');
    await openLunchChildren(tester);

    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    expect(
      find.text(
        '3 ילדים עוד לא בחרו: מאיה, איתי, שירה.\n'
        'עדיין בסבב נוסף: דני.\n'
        'הבחירות נשמרות בהיסטוריה.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('סגור ארוחה'));
    await tester.pumpAndSettle();
    final dani = (await k.repo.loadSelections(meal.session!.id))
        .where((s) => s.childId == 'c1');
    expect(dani.map((s) => s.round), [1, 1]);
  });

  testWidgets('AC-3.9: when everyone chose, the dialog only asks', (
    tester,
  ) async {
    final k = await today();
    final meal = await k.baseState();
    await meal.saveChoice('c4', {'rice': 1});
    await k.choose(meal, 'c5', {'pasta': 1}, 12, 52);
    await k.choose(meal, 'c6', {}, 12, 53);
    await openLunchChildren(tester);

    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    expect(find.text('לסגור את ארוחת הצהריים?'), findsOneWidget);
    expect(find.textContaining('עוד לא בחר'), findsNothing);
    expect(find.textContaining('בסבב נוסף'), findsNothing);
  });

  testWidgets('AC-3.10 / AC-3.11: closing returns to the meal selection, '
      'empties the kitchen, and lunch starts again from zero', (tester) async {
    await (await today()).baseState();
    await openLunchChildren(tester);

    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('סגור ארוחה'));
    await tester.pumpAndSettle();
    expect(mealTypeScreen, findsOneWidget);
    expect(closeButton, findsNothing);

    // The kitchen has no open meal any more.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('מטבח'));
    await tester.pumpAndSettle();
    expect(find.text('אין ארוחה פתוחה כרגע'), findsOneWidget);

    // AC-3.11: opening lunch again starts a new meal.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ארוחה'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('צהריים'));
    await tester.pumpAndSettle();
    expect(find.text('צהריים · 0 מתוך 6 סיימו'), findsOneWidget);
    expect(find.text('ממתין'), findsNWidgets(6));
  });

  testWidgets('AC-3.13: a double tap on "close" closes once and leaves '
      'one screen only', (tester) async {
    final k = await today();
    await k.baseState();
    await openLunchChildren(tester);

    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    final confirm = find.text('סגור ארוחה');
    await tester.tap(confirm);
    await tester.tap(confirm, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(mealTypeScreen, findsOneWidget); // not the home screen
    expect(find.text('מטבח'), findsNothing);
    final sessions = await k.repo.loadSessionsOn(
      k.day.toString().substring(0, 10),
    );
    expect(sessions, hasLength(1));
    expect(sessions.single.isOpen, isFalse);
  });

  testWidgets('a double tap on "סגירת ארוחה" opens one dialog', (tester) async {
    await (await today()).baseState();
    await openLunchChildren(tester);
    await tester.tap(closeButton);
    await tester.tap(closeButton, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('לסגור את ארוחת הצהריים?'), findsOneWidget);
  });
}
