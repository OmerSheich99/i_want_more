import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/local_menu_repository.dart';
import 'package:i_want_more/features/menu/widgets/meal_tab.dart';
import 'package:i_want_more/main.dart';
import 'package:i_want_more/models/daily_menu.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_driver.dart';
import '../../helpers/menus.dart';

/// The alert and the permanent line about a missing menu (PRD F6, FR-6.7).
void main() {
  final day = DateTime(2026, 12, 29);
  late DateTime now;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 29, 8);
  });

  final alert = find.text('עוד לא הוגדר תפריט להיום');
  final line = find.textContaining('חסר תפריט להיום: ');
  const all = 'בוקר, צהריים, פרי';

  Future<void> tap(WidgetTester tester, Finder f) async {
    now = now.add(const Duration(seconds: 1));
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> startApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(960, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      IWantMoreApp(
        key: UniqueKey(),
        prefs: await SharedPreferences.getInstance(),
        tts: FakeTts(),
        clock: () => now,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// To the background and back, [at] another time.
  Future<void> comeBack(WidgetTester tester, {DateTime? at}) async {
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    if (at != null) now = at;
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
  }

  Future<void> set(MealType type, {String date = '2026-12-29'}) async =>
      (await menuRepository()).saveMenu(
        DailyMenu(date: date, mealType: type, foodIds: exampleMenus[type]!),
      );

  final nextMorning = DateTime(2026, 12, 30, 7, 30);

  testWidgets('AC-6.21: a new day: the alert, and "now" opens breakfast', (
    tester,
  ) async {
    await startApp(tester);
    expect(alert, findsOneWidget);
    expect(find.text('חסר: $all'), findsOneWidget);
    await tap(tester, find.text('להגדיר עכשיו'));
    final tab = tester.widget<MealTab>(find.widgetWithText(MealTab, 'בוקר'));
    expect(tab.selected, isTrue);
    await tap(tester, find.byKey(const ValueKey('menu_bread')));
    await tap(tester, find.byType(BackButton));
    // Not again in this entry; the line shows what is still missing.
    expect(alert, findsNothing);
    expect(find.text('חסר תפריט להיום: צהריים, פרי'), findsOneWidget);
  });

  testWidgets('AC-6.22: "later" leaves the line; no second alert', (
    tester,
  ) async {
    await startApp(tester);
    await tap(tester, find.text('אחר כך'));
    expect(alert, findsNothing);
    expect(find.text('חסר תפריט להיום: $all'), findsOneWidget);
    for (final label in ['ארוחה', 'מטבח', 'תפריט היום']) {
      await tap(tester, find.text(label));
      expect(line, findsNothing);
      await tap(tester, find.byType(BackButton));
      expect(alert, findsNothing, reason: label);
      expect(line, findsOneWidget);
    }
    // Back from the background on the same day is not a new entry.
    await comeBack(tester);
    expect(alert, findsNothing);
    // A tap on the line opens the first missing meal.
    await set(MealType.breakfast);
    await comeBack(tester);
    await tap(tester, line);
    final tab = tester.widget<MealTab>(find.widgetWithText(MealTab, 'צהריים'));
    expect(tab.selected, isTrue);
  });

  testWidgets('AC-6.23: only what is missing; nothing on a set day', (
    tester,
  ) async {
    await set(MealType.breakfast);
    await set(MealType.lunch);
    await startApp(tester);
    expect(find.text('חסר: פרי'), findsOneWidget);
    expect(find.text('חסר תפריט להיום: פרי'), findsOneWidget);

    await set(MealType.fruit);
    await startApp(tester);
    expect(alert, findsNothing);
    expect(line, findsNothing);
  });

  testWidgets('AC-6.19: corrupted menus: no crash, the alert', (tester) async {
    SharedPreferences.setMockInitialValues({
      LocalMenuRepository.menusKey: '[{"date":',
    });
    await startApp(tester);
    expect(find.text('חסר: $all'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AC-6.24: back at home on a new day, once', (tester) async {
    await setExampleMenus(day);
    await startApp(tester);
    expect(alert, findsNothing);
    await comeBack(tester, at: nextMorning);
    expect(find.text('חסר: $all'), findsOneWidget);
    await tap(tester, find.text('אחר כך'));
    await comeBack(tester);
    expect(alert, findsNothing);
    expect(line, findsOneWidget);
  });

  testWidgets('AC-6.24: an alert left open overnight comes for the new day', (
    tester,
  ) async {
    await set(MealType.breakfast);
    await set(MealType.lunch);
    await startApp(tester);
    expect(find.text('חסר: פרי'), findsOneWidget);
    await comeBack(tester, at: nextMorning);
    await tap(tester, find.text('אחר כך'));
    expect(find.text('חסר: $all'), findsOneWidget);
    await tap(tester, find.text('אחר כך'));
    expect(alert, findsNothing);
  });

  testWidgets('FR-6.7: a new day on another screen: waits for home, once', (
    tester,
  ) async {
    await setExampleMenus(day);
    await startApp(tester);
    await tap(tester, find.text('מטבח'));
    await comeBack(tester, at: nextMorning);
    expect(alert, findsNothing);
    await tap(tester, find.byType(BackButton));
    expect(find.text('חסר: $all'), findsOneWidget);
    await tap(tester, find.text('אחר כך'));
    await tap(tester, find.text('מטבח'));
    await tap(tester, find.byType(BackButton));
    expect(alert, findsNothing);
  });

  testWidgets('FR-6.2: the menu screen moves to the new day', (tester) async {
    await setExampleMenus(day);
    await startApp(tester);
    await tap(tester, find.text('תפריט היום'));
    expect(find.text('תפריט היום · 29.12'), findsOneWidget);
    await comeBack(tester, at: nextMorning);
    expect(alert, findsNothing);
    expect(find.text('תפריט היום · 30.12'), findsOneWidget);
    await tap(tester, find.text('העתקה מיום 29.12'));
    await tap(tester, find.byType(BackButton));
    expect(find.text('חסר: צהריים, פרי'), findsOneWidget);
  });

  testWidgets('AC-6.25: never in child mode, also on a new day', (
    tester,
  ) async {
    await set(MealType.breakfast);
    await set(MealType.lunch);
    await startApp(tester);
    await tap(tester, find.text('אחר כך'));
    await tap(tester, find.text('ארוחה'));
    await tap(tester, find.text('צהריים'));
    await tap(tester, find.text('דני'));
    expect(find.text('שלב 1 מתוך 5'), findsOneWidget);
    await comeBack(tester, at: nextMorning); // handwashing
    expect(alert, findsNothing);
    await washToBoard(tester);
    await comeBack(tester, at: DateTime(2026, 12, 31, 8)); // choice board
    expect(alert, findsNothing);
    expect(line, findsNothing);
    expect(choiceBoard, findsOneWidget);

    // It waits until staff is back at home.
    await leaveBoard(tester);
    await tap(tester, find.byType(BackButton));
    expect(alert, findsNothing);
    await tap(tester, find.byType(BackButton));
    expect(alert, findsOneWidget);
  });
}
