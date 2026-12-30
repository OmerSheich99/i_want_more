import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/data/local_menu_repository.dart';
import 'package:i_want_more/features/choice_board/widgets/food_tile.dart';
import 'package:i_want_more/features/menu/widgets/meal_tab.dart';
import 'package:i_want_more/main.dart';
import 'package:i_want_more/models/child_meal_progress.dart';
import 'package:i_want_more/models/daily_menu.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_driver.dart';
import '../../helpers/kindergarten.dart';
import '../../helpers/menus.dart';

/// The daily menu and "sold out" in the meal flow: S02a, S03, S05, S06, S07.
void main() {
  const lunch = MealType.lunch;
  const today = '2026-12-29';
  final day = DateTime(2026, 12, 29);
  late DateTime now;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 29, 12, 50);
  });

  Future<void> tap(WidgetTester tester, Finder f) async {
    now = now.add(const Duration(seconds: 1)); // not a double tap
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder onBoard(String id) => find.byKey(ValueKey('food_$id'));
  Finder onMenu(String id) => find.byKey(ValueKey('menu_$id'));
  Finder card(String childId) => find.byKey(ValueKey(childId));
  Finder inCard(String childId, String text) =>
      find.descendant(of: card(childId), matching: find.text(text));
  Set<String> board(WidgetTester tester) => {
    for (final t in tester.widgetList<FoodTile>(find.byType(FoodTile)))
      t.food.id,
  };

  Future<void> startApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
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
    // The alert about the other meals (FR-6.7) is tested on its own.
    final later = find.text('אחר כך');
    if (later.evaluate().isNotEmpty) await tap(tester, later);
  }

  Future<void> goToMeal(WidgetTester tester, [String meal = 'צהריים']) async {
    await tap(tester, find.text('ארוחה'));
    await tap(tester, find.text(meal));
  }

  Future<void> soldOut(LocalMealRepository repo, Set<String> ids) async {
    final s = await repo.findOpenSession(today, lunch);
    await repo.updateSession(s!.id, (s) => s.copyWith(soldOutFoodIds: ids));
  }

  Future<ChildMealProgress> stored(
    LocalMealRepository repo,
    String childId,
  ) async {
    final s = await repo.findOpenSession(today, lunch);
    final all = await repo.loadProgress(s!.id);
    return all.firstWhere((p) => p.childId == childId);
  }

  testWidgets('AC-6.2: the board follows the menu, nothing moves', (
    tester,
  ) async {
    await setExampleMenus(day);
    await startApp(tester);
    await tap(tester, find.text('תפריט היום'));
    await tap(tester, find.widgetWithText(MealTab, 'צהריים'));
    await tap(tester, onMenu('pasta'));
    await tap(tester, onMenu('apple'));
    await tap(tester, find.byType(BackButton));
    await goToMeal(tester);
    await tap(tester, find.text('דני'));
    await washToBoard(tester);
    expect(board(tester), {'bread', 'meatball', 'rice', 'cucumber', 'apple'});
    // Apple is in column 1 of the last row: under rice, beside cucumber.
    final apple = tester.getCenter(onBoard('apple'));
    expect(apple.dx, closeTo(tester.getCenter(onBoard('rice')).dx, 1));
    expect(apple.dy, closeTo(tester.getCenter(onBoard('cucumber')).dy, 1));
  });

  testWidgets('AC-6.5: a meal without a menu does not open', (tester) async {
    // Only yesterday has menus.
    await setExampleMenus(DateTime(2026, 12, 28));
    final repo = LocalMealRepository(await SharedPreferences.getInstance());
    const title = 'עוד לא הוגדר תפריט לצהריים היום';
    // The fruit menu is set: it does not open lunch.
    await (await menuRepository()).saveMenu(
      const DailyMenu(
        date: today,
        mealType: MealType.fruit,
        foodIds: {'apple'},
      ),
    );
    await startApp(tester);
    await goToMeal(tester);
    expect(find.text(title), findsOneWidget);
    await tap(tester, find.text('ביטול'));
    expect(find.text('בחירת ארוחה'), findsOneWidget);
    expect(await repo.loadSessionsOn(today), isEmpty);

    await tap(tester, find.text('צהריים'));
    await tap(tester, find.text('להגדיר עכשיו'));
    final tab = find.widgetWithText(MealTab, 'צהריים');
    expect(tester.widget<MealTab>(tab).selected, isTrue);
    await tap(tester, find.text('העתקה מיום 28.12'));
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('צהריים'));
    expect(find.text('צהריים · 0 מתוך 6 סיימו'), findsOneWidget);
  });

  testWidgets('AC-6.9 – AC-6.13: "sold out" in the middle of the meal', (
    tester,
  ) async {
    final k = await Kindergarten.create(day: day);
    await k.baseState();
    now = k.now;
    await startApp(tester);
    await goToMeal(tester);

    // Two taps from the children to "sold out" (section 6).
    await tap(tester, find.text('תפריט'));
    await tap(tester, onMenu('meatball'));
    await tap(tester, find.byType(BackButton));

    // AC-6.9: Maya's board.
    await tap(tester, find.text('מאיה'));
    expect(board(tester), {'bread', 'rice', 'cucumber'});
    await leaveBoard(tester);

    // AC-6.10: Dani's extra round.
    await tap(tester, inCard('c1', 'עוד צלחת'));
    expect(board(tester), {'bread', 'rice', 'pasta', 'cucumber'});
    await tap(tester, onBoard('rice'));
    await tap(tester, find.text('סיימתי'));

    // AC-6.11: replacing Noa's pasta.
    await tap(tester, inCard('c2', 'תיעוד'));
    await tap(tester, find.text('החלפה').last);
    expect(find.text('במקום פסטה'), findsOneWidget);
    Finder option(String text) => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(text),
    );
    expect(option('אורז'), findsOneWidget);
    expect(option('קציצה'), findsNothing);
    await tap(tester, find.text('ביטול'));
    await tap(tester, find.byType(BackButton));

    // AC-6.12: back on the menu; AC-6.13: apple added.
    await tap(tester, find.text('תפריט'));
    await tap(tester, onMenu('meatball'));
    await tap(tester, onMenu('apple'));
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('מאיה'));
    expect(board(tester), {'bread', 'meatball', 'rice', 'cucumber', 'apple'});
    await leaveBoard(tester);

    // AC-6.13: a second tap is "sold out".
    await tap(tester, find.text('תפריט'));
    await tap(tester, onMenu('apple'));
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('מאיה'));
    expect(board(tester), {'bread', 'meatball', 'rice', 'cucumber'});
  });

  testWidgets('AC-6.9: the kitchen keeps the sold-out food that was chosen', (
    tester,
  ) async {
    final k = await Kindergarten.create(day: day);
    await k.baseState();
    now = k.now;
    await soldOut(k.repo, {'meatball'});
    await startApp(tester);
    await tap(tester, find.text('מטבח'));
    expect(find.bySemanticsLabel('להכנה: קציצה ×3'), findsOneWidget);
  });

  testWidgets('AC-6.14: closing ends "sold out"; it stays in the history', (
    tester,
  ) async {
    final k = await Kindergarten.create(day: day);
    await k.baseState();
    now = k.now;
    await startApp(tester);
    await goToMeal(tester);
    await tap(tester, find.text('תפריט'));
    await tap(tester, onMenu('meatball'));
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('סגירת ארוחה'));
    await tap(tester, find.byType(FilledButton).last);
    expect(find.text('בחירת ארוחה'), findsOneWidget);
    final closed = (await k.repo.loadSessionsOn(today)).single;
    expect(closed.isOpen, isFalse);
    expect(closed.soldOutFoodIds, {'meatball'});

    await tap(tester, find.text('צהריים'));
    await tap(tester, find.text('דני'));
    await washToBoard(tester);
    expect(board(tester), exampleMenus[lunch]);
  });

  testWidgets('AC-6.18: an open meal saved before F6 asks for a menu and '
      'goes on', (tester) async {
    final k = await Kindergarten.create(day: day);
    await k.roundTwoState();
    now = k.now;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(LocalMenuRepository.menusKey);
    final sessions = [
      for (final s in jsonDecode(
        prefs.getString(LocalMealRepository.sessionsKey)!,
      ) as List)
        {...s as Map<String, dynamic>}..remove('soldOutFoodIds'),
    ];
    await prefs.setString(
      LocalMealRepository.sessionsKey,
      jsonEncode(sessions),
    );
    await setExampleMenus(DateTime(2026, 12, 28));

    await tester.runAsync(() async {
      expect(await k.meal().openMeal(lunch), isFalse);
    });
    await startApp(tester);
    await goToMeal(tester);
    await tap(tester, find.text('להגדיר עכשיו'));
    final tab = find.widgetWithText(MealTab, 'צהריים');
    expect(tester.widget<MealTab>(tab).state, 'לא הוגדר');
    await tap(tester, find.text('העתקה מיום 28.12'));
    expect(tester.widget<MealTab>(tab).state, 'פתוחה');
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('צהריים'));
    expect(await k.repo.loadSessionsOn(today), hasLength(1));
    expect(inCard('c4', 'בארוחה'), findsOneWidget);
    expect((await stored(k.repo, 'c1')).round, 2);
    await tap(tester, inCard('c1', 'תיעוד'));
    expect(find.textContaining('סבב 2'), findsOneWidget);
  });

  group('AC-6.20: nothing left to choose', () {
    late Kindergarten k;

    Future<void> openSoldOut(WidgetTester tester) async {
      k = await Kindergarten.create(day: day);
      await k.baseState();
      now = k.now;
      await soldOut(k.repo, exampleMenus[lunch]!);
      await startApp(tester);
      await goToMeal(tester);
    }

    Future<void> doneOnEmptyBoard(WidgetTester tester) async {
      expect(find.byType(EmptySlot), findsNWidgets(9));
      expect(find.textContaining('נגמר'), findsNothing);
      await tap(tester, find.text('סיימתי'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(choiceBoard, findsNothing);
      expect(find.text('סגירת ארוחה'), findsOneWidget);
    }

    testWidgets('"done" saves nothing: no false refusal', (tester) async {
      await openSoldOut(tester);
      await tap(tester, find.text('מאיה'));
      await doneOnEmptyBoard(tester);
      expect(inCard('c4', 'בארוחה'), findsOneWidget);
      final maya = await stored(k.repo, 'c4');
      expect(maya.status, MealProgressStatus.atMeal);
      expect(maya.refused, isFalse);
      expect(maya.choseAt, isNull);
      // The board opens again, and the staff button also leaves it.
      await tap(tester, find.text('מאיה'));
      await leaveBoard(tester);
      expect(choiceBoard, findsNothing);
    });

    testWidgets('an extra round is cancelled', (tester) async {
      await openSoldOut(tester);
      await tap(tester, inCard('c1', 'עוד צלחת'));
      await doneOnEmptyBoard(tester);
      final dani = await stored(k.repo, 'c1');
      expect(dani.status, MealProgressStatus.chose);
      expect(dani.round, 1);
      expect(dani.inExtraRound, isFalse);
      expect(inCard('c1', 'עוד צלחת'), findsOneWidget);
    });

    testWidgets('a child who refused before stays as is', (tester) async {
      await openSoldOut(tester);
      final before = (await stored(k.repo, 'c3')).toJson();
      await tap(tester, inCard('c3', 'בחירת צלחת'));
      await doneOnEmptyBoard(tester);
      expect((await stored(k.repo, 'c3')).toJson(), before);
    });

    testWidgets('also when only this child has nothing', (tester) async {
      await openSoldOut(tester);
      // Pasta is back, and it is not on Maya's safe board.
      await tap(tester, find.text('תפריט'));
      expect(
        find.text('אין אף מאכל ל: דני, נועה, יואב, מאיה, איתי, שירה'),
        findsOneWidget,
      );
      await tap(tester, onMenu('pasta'));
      expect(find.text('אין אף מאכל ל: מאיה'), findsOneWidget);
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.text('מאיה'));
      await doneOnEmptyBoard(tester);
      expect((await stored(k.repo, 'c4')).choseAt, isNull);
      // Dani has pasta: an empty plate still asks (F4).
      await tap(tester, inCard('c1', 'עוד צלחת'));
      await tap(tester, find.text('סיימתי'));
      expect(find.text('לסיים בלי עוד צלחת?'), findsOneWidget);
    });
  });

  testWidgets('section 11: after midnight the meal keeps its own menu', (
    tester,
  ) async {
    final k = await Kindergarten.create(day: day);
    await k.baseState();
    now = DateTime(2026, 12, 29, 23, 55);
    await startApp(tester);
    await goToMeal(tester);
    now = DateTime(2026, 12, 30, 0, 5);
    await tap(tester, find.text('תפריט'));
    expect(find.text('תפריט היום · 29.12'), findsOneWidget);
    await tap(tester, onMenu('rice'));
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('מאיה'));
    expect(board(tester), {'bread', 'meatball', 'cucumber'});
    final s = await k.repo.findOpenSession(today, lunch);
    expect(s?.soldOutFoodIds, {'rice'});
  });
}
