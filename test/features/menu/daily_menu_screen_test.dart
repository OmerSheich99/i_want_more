import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/core/app_theme.dart';
import 'package:i_want_more/features/menu/daily_menu_controller.dart';
import 'package:i_want_more/features/menu/widgets/meal_tab.dart';
import 'package:i_want_more/features/menu/widgets/menu_food_tile.dart';
import 'package:i_want_more/main.dart';
import 'package:i_want_more/models/daily_menu.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_driver.dart';
import '../../helpers/kindergarten.dart';
import '../../helpers/menus.dart';

void main() {
  const lunch = MealType.lunch;
  final day = DateTime(2026, 12, 29);
  late DateTime now;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 29, 8);
  });

  Future<void> tap(WidgetTester tester, Finder f) async {
    now = now.add(const Duration(seconds: 1)); // not a double tap
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder tile(String id) => find.byKey(ValueKey('menu_$id'));
  Finder tab(String label) => find.widgetWithText(MealTab, label);
  MenuFoodState state(WidgetTester tester, String id) =>
      tester.widget<MenuFoodTile>(tile(id)).state;
  String tabState(WidgetTester tester, String label) =>
      tester.widget<MealTab>(tab(label)).state;

  Future<void> startApp(
    WidgetTester tester, {
    Size size = const Size(1280, 800),
  }) async {
    tester.view.physicalSize = size;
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

  Future<void> openMenu(WidgetTester tester, {Size? size}) async {
    await startApp(tester, size: size ?? const Size(1280, 800));
    await tap(tester, find.text('תפריט היום'));
  }

  testWidgets('AC-6.1: lunch, in the places of the child board', (
    tester,
  ) async {
    await setExampleMenus(day);
    await openMenu(tester);
    expect(find.text('תפריט היום · 29.12'), findsOneWidget);
    expect(tester.widget<MealTab>(tab('בוקר')).selected, isTrue);
    await tap(tester, tab('צהריים'));
    expect(tester.widget<MealTab>(tab('צהריים')).selected, isTrue);

    const order = [
      'bread', 'egg', 'cheese', //
      'meatball', 'rice', 'pasta',
      'cucumber', 'apple', 'banana',
    ];
    for (var i = 0; i < 9; i++) {
      final onMenu = exampleMenus[lunch]!.contains(order[i]);
      expect(
        state(tester, order[i]),
        onMenu ? MenuFoodState.onMenu : MenuFoodState.notToday,
      );
      expect(
        find.descendant(
          of: tile(order[i]),
          matching: find.text(onMenu ? 'בתפריט' : 'לא היום'),
        ),
        findsOneWidget,
      );
      final at = tester.getCenter(tile(order[i]));
      // Column 0 is on the right; the next row is below.
      if (i % 3 > 0) {
        expect(at.dx, lessThan(tester.getCenter(tile(order[i - 1])).dx));
      }
      if (i >= 3) {
        expect(at.dy, greaterThan(tester.getCenter(tile(order[i - 3])).dy));
      }
    }
    expect(tabState(tester, 'בוקר'), '4 מאכלים');
    expect(tabState(tester, 'צהריים'), '5 מאכלים');
    expect(tabState(tester, 'פרי'), '3 מאכלים');

    await tap(tester, find.byType(BackButton));
    expect(find.text('מטבח'), findsOneWidget);
  });

  testWidgets('AC-6.4, AC-6.17: the last food stays; who is left without '
      'food', (tester) async {
    await openMenu(tester);
    expect(tabState(tester, 'בוקר'), 'לא הוגדר');
    expect(find.textContaining('אין אף מאכל'), findsNothing);
    await tap(tester, tile('egg'));
    expect(tabState(tester, 'בוקר'), 'מאכל אחד');
    expect(find.text('אין אף מאכל ל: יואב'), findsOneWidget);
    await tap(tester, tile('egg'));
    expect(find.text('צריך לפחות מאכל אחד בתפריט'), findsOneWidget);
    expect(state(tester, 'egg'), MenuFoodState.onMenu);
    await tap(tester, tile('bread'));
    expect(find.text('צריך לפחות מאכל אחד בתפריט'), findsNothing);
    expect(find.textContaining('אין אף מאכל'), findsNothing);
  });

  testWidgets('AC-6.8: nothing to copy', (tester) async {
    await openMenu(tester);
    final copy = find.widgetWithText(FilledButton, 'העתקה מהיום הקודם');
    expect(tester.widget<FilledButton>(copy).onPressed, isNull);
  });

  testWidgets('AC-6.6, AC-6.7, AC-6.26: copy shows the date and asks before '
      'it replaces', (tester) async {
    final menus = await menuRepository();
    await menus.saveMenu(
      const DailyMenu(
        date: '2026-12-24',
        mealType: MealType.breakfast,
        foodIds: {'cheese', 'cucumber'},
      ),
    );
    await openMenu(tester);
    final copy = find.text('העתקה מיום 24.12');
    const question = 'להחליף את התפריט של היום?';
    await tap(tester, copy);
    expect(find.text(question), findsNothing);
    expect(state(tester, 'cheese'), MenuFoodState.onMenu);

    await tap(tester, tile('cheese'));
    await tap(tester, copy);
    expect(find.text(question), findsOneWidget);
    await tap(tester, find.text('ביטול'));
    expect(state(tester, 'cheese'), MenuFoodState.notToday);
    await tap(tester, copy);
    await tap(tester, find.text('כן, להחליף'));
    expect(state(tester, 'cheese'), MenuFoodState.onMenu);
  });

  testWidgets('a double tap on copy does not ask about its own copy', (
    tester,
  ) async {
    await setExampleMenus(DateTime(2026, 12, 28));
    await openMenu(tester);
    final copy = find.text('העתקה מיום 28.12');
    await tester.tap(copy);
    await tester.pump();
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tabState(tester, 'בוקר'), '4 מאכלים');
  });

  testWidgets('FR-6.1, FR-6.8: from the meal, straight to it; "sold out" in '
      'text, and back', (tester) async {
    await setExampleMenus(day);
    final k = await Kindergarten.create(day: day);
    await k.baseState();
    now = k.now;
    await startApp(tester);
    await tap(tester, find.text('ארוחה'));
    await tap(tester, find.text('צהריים'));
    await tap(tester, find.text('תפריט'));
    expect(tabState(tester, 'צהריים'), 'פתוחה');
    expect(tester.widget<MealTab>(tab('צהריים')).selected, isTrue);
    expect(find.textContaining('העתקה'), findsNothing);
    expect(find.textContaining('לחיצה על מאכל בתפריט'), findsOneWidget);
    await tap(tester, tile('meatball'));
    expect(
      find.descendant(of: tile('meatball'), matching: find.text('נגמר')),
      findsOneWidget,
    );
    await tap(tester, tile('meatball'));
    expect(find.text('נגמר'), findsNothing);
    await tap(tester, find.byType(BackButton));
    expect(find.text('סגירת ארוחה'), findsOneWidget);
  });

  testWidgets('NFR-6.6: on a phone in landscape the state text is not cut', (
    tester,
  ) async {
    await setExampleMenus(day);
    // Pixel 10 Pro: 952×427 dp, less the status, navigation and camera bars.
    tester.view.padding = const FakeViewPadding(top: 53, bottom: 24, left: 52);
    await openMenu(tester, size: const Size(952, 427));
    expect(tester.takeException(), isNull); // no overflow
    final tileRect = tester.getRect(tile('bread'));
    final text = find.descendant(
      of: tile('bread'),
      matching: find.text('בתפריט'),
    );
    expect(tileRect.height, greaterThanOrEqualTo(AppTheme.minStaffButton));
    expect(tileRect.contains(tester.getRect(text).topLeft), isTrue);
    expect(tileRect.contains(tester.getRect(text).bottomRight), isTrue);
  });

  for (final size in [const Size(960, 600), const Size(1280, 800)]) {
    testWidgets('NFR-6.3: everything fits at ${size.width}×${size.height}', (
      tester,
    ) async {
      await setExampleMenus(DateTime(2026, 12, 28));
      await openMenu(tester, size: size);
      final screen = Offset.zero & size;
      for (final f in [
        find.byType(MenuFoodTile),
        find.byType(MealTab),
        find.byType(FilledButton),
      ]) {
        for (final e in f.evaluate()) {
          final rect = tester.getRect(find.byWidget(e.widget));
          expect(screen.contains(rect.topLeft), isTrue);
          expect(screen.contains(rect.bottomRight), isTrue);
          expect(rect.height, greaterThanOrEqualTo(AppTheme.minStaffButton));
          expect(rect.width, greaterThanOrEqualTo(AppTheme.minStaffButton));
        }
      }
      expect(find.byType(Scrollable), findsNothing);
    });

    testWidgets('FR-6.1: the three home buttons are in one row at '
        '${size.width}', (tester) async {
      await setExampleMenus(day);
      await startApp(tester, size: size);
      final centers = [
        for (final label in ['ארוחה', 'מטבח', 'תפריט היום'])
          tester.getCenter(find.text(label)),
      ];
      expect(centers.map((c) => c.dy).toSet(), hasLength(1));
      expect(centers[0].dx, greaterThan(centers[1].dx));
      expect(centers[1].dx, greaterThan(centers[2].dx));
    });
  }
}
