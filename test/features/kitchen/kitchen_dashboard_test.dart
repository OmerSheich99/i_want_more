import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/main.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_driver.dart';
import '../../helpers/kindergarten.dart';
import '../../helpers/menus.dart';

/// Starts the app on stored data and opens "מטבח" from the staff home.
Future<void> openKitchen(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await setExampleMenus(DateTime.now());
  await tester.pumpWidget(
    IWantMoreApp(prefs: await SharedPreferences.getInstance(), tts: FakeTts()),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('מטבח'));
  await tester.pumpAndSettle();
}

Future<Kindergarten> today() => Kindergarten.create(day: DateTime.now());

Finder label(String text) => find.bySemanticsLabel(text);

double yOf(WidgetTester tester, Finder f) => tester.getCenter(f).dy;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('AC-3.1: no open meal', (tester) async {
    await openKitchen(tester);
    expect(find.text('דשבורד מטבח'), findsOneWidget);
    expect(find.text('אין ארוחה פתוחה כרגע'), findsOneWidget);
  });

  testWidgets('AC-3.2: header and totals in board order', (tester) async {
    await (await today()).baseState();
    await openKitchen(tester);

    expect(find.text('צהריים · 3 מתוך 6 בחרו'), findsOneWidget);
    final meatball = label('להכנה: קציצה ×3');
    final rice = label('להכנה: אורז ×1');
    final pasta = label('להכנה: פסטה ×1');
    expect(meatball, findsOneWidget);
    expect(yOf(tester, meatball), lessThan(yOf(tester, rice)));
    expect(yOf(tester, rice), lessThan(yOf(tester, pasta)));
    expect(find.bySemanticsLabel(RegExp('^להכנה: לחם')), findsNothing);
    // One open meal: no meal chips.
    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('AC-3.3 / AC-3.4: per child and who did not choose yet', (
    tester,
  ) async {
    await (await today()).baseState();
    await openKitchen(tester);

    final dani = label('דני: קציצה ×2, אורז, סבב 1 · 12:41');
    final noa = label('נועה: קציצה, פסטה, סבב 1 · 12:43');
    final yoav = label('יואב: לא רוצה לאכול, סבב 1 · 12:44');
    expect(dani, findsOneWidget);
    expect(yOf(tester, dani), lessThan(yOf(tester, noa)));
    expect(yOf(tester, noa), lessThan(yOf(tester, yoav)));
    expect(
      label('עוד לא בחרו: מאיה (בארוחה) · איתי (ממתין) · שירה (ממתין)'),
      findsOneWidget,
    );
    // Totals are on the right (RTL start), children on the left.
    expect(
      tester.getCenter(label('להכנה: קציצה ×3')).dx,
      greaterThan(tester.getCenter(dani).dx),
    );
  });

  testWidgets('AC-3.5: opening again shows a new choice', (tester) async {
    final k = await today();
    final meal = await k.baseState();
    await openKitchen(tester);
    expect(label('להכנה: אורז ×1'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    k.at(12, 50);
    await meal.saveChoice('c4', {'rice': 1}); // Maya
    await tester.tap(find.text('מטבח'));
    await tester.pumpAndSettle();

    expect(find.text('צהריים · 4 מתוך 6 בחרו'), findsOneWidget);
    expect(label('להכנה: אורז ×2'), findsOneWidget);
    expect(label('מאיה: אורז, סבב 1 · 12:50'), findsOneWidget);
  });

  testWidgets('AC-3.7: two open meals, switch with the chips', (tester) async {
    final k = await today();
    final breakfast = k.meal();
    k.at(8, 0);
    await breakfast.openMeal(MealType.breakfast);
    await k.choose(breakfast, 'c1', {'bread': 1}, 8, 10);
    await k.baseState();
    await openKitchen(tester);

    expect(find.byType(ChoiceChip), findsNWidgets(2));
    expect(find.text('צהריים · 3 מתוך 6 בחרו'), findsOneWidget);

    await tester.tap(find.text('בוקר · פתוחה'));
    await tester.pumpAndSettle();
    expect(find.text('בוקר · 1 מתוך 6 בחרו'), findsOneWidget);
    expect(label('להכנה: לחם ×1'), findsOneWidget);
  });

  testWidgets('AC-3.15: corrupted data does not crash the dashboard', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      LocalMealRepository.sessionsKey: '[{"id":',
      LocalMealRepository.progressKey: '{{',
      LocalMealRepository.selectionsKey: 'not json',
    });
    await openKitchen(tester);
    expect(find.text('אין ארוחה פתוחה כרגע'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AC-3.14: a meal closed today can be viewed, read only', (
    tester,
  ) async {
    final k = await today();
    final meal = await k.baseState();
    k.at(13, 5);
    await meal.closeMeal();
    await openKitchen(tester);

    expect(find.text('אין ארוחה פתוחה כרגע'), findsOneWidget);
    await tester.tap(find.text('צהריים · נסגרה 13:05'));
    await tester.pumpAndSettle();

    expect(
      find.text('צהריים · 3 מתוך 6 בחרו · נסגרה (לקריאה בלבד)'),
      findsOneWidget,
    );
    expect(label('להכנה: קציצה ×3'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
  });
}
