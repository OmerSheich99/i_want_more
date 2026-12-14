import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/features/choice_board/widgets/food_tile.dart';

import '../../helpers/app_driver.dart';

Finder tile(String foodId) => find.byKey(ValueKey('food_$foodId'));
Finder onPlate(String label) => find.bySemanticsLabel('בצלחת: $label');

/// Dani, lunch, "before" washing done: the board is open.
Future<FakeTts> openDaniBoard(WidgetTester tester) async {
  final tts = await openLunchAndTap(tester, 'דני');
  await washToBoard(tester);
  expect(choiceBoard, findsOneWidget);
  return tts;
}

void main() {
  testWidgets('AC-2.1: board shows the lunch foods, 4 slots stay empty', (
    tester,
  ) async {
    await openDaniBoard(tester);
    for (final id in ['bread', 'meatball', 'rice', 'pasta', 'cucumber']) {
      expect(tile(id), findsOneWidget, reason: id);
    }
    expect(find.byType(EmptySlot), findsNWidgets(4));
    // Fixed position: bread is the top-right slot (RTL start).
    final bread = tester.getCenter(tile('bread'));
    final meatball = tester.getCenter(tile('meatball'));
    final rice = tester.getCenter(tile('rice'));
    expect(bread.dy, lessThan(meatball.dy)); // row 1 above row 2
    expect(meatball.dx, greaterThan(rice.dx)); // column 0 is on the right
    expect((bread.dx - meatball.dx).abs(), lessThan(1)); // same column
  });

  testWidgets('AC-2.4: a tap reads the name and puts it on the plate', (
    tester,
  ) async {
    final tts = await openDaniBoard(tester);
    tts.spoken.clear();
    await tester.tap(tile('meatball'));
    await tester.pumpAndSettle();
    expect(tts.spoken, ['קציצה']);
    expect(onPlate('קציצה'), findsOneWidget);
  });

  testWidgets('AC-2.5: a fast double tap puts one on the plate, read once', (
    tester,
  ) async {
    final tts = await openDaniBoard(tester);
    tts.spoken.clear();
    await tester.tap(tile('meatball'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(tile('meatball'));
    await tester.pumpAndSettle();
    expect(onPlate('קציצה'), findsOneWidget);
    expect(onPlate('קציצה ×2'), findsNothing);
    expect(tts.spoken, ['קציצה']);
  });

  testWidgets('AC-2.7: an empty slot does nothing', (tester) async {
    final tts = await openDaniBoard(tester);
    tts.spoken.clear();
    await tester.tap(find.byType(EmptySlot).first);
    await tester.pumpAndSettle();
    expect(tts.spoken, isEmpty);
    expect(find.bySemanticsLabel(RegExp('^בצלחת')), findsNothing);
  });

  testWidgets('AC-2.8: a tap on the plate removes the food', (tester) async {
    await openDaniBoard(tester);
    await tester.tap(tile('rice'));
    await tester.pumpAndSettle();
    await tester.tap(onPlate('אורז'));
    await tester.pumpAndSettle();
    expect(onPlate('אורז'), findsNothing);
  });

  testWidgets('AC-2.9: "done" saves and returns; the child chose', (
    tester,
  ) async {
    await openDaniBoard(tester);
    await tester.tap(tile('meatball'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('סיימתי'));
    await tester.pumpAndSettle();
    expect(choiceBoard, findsNothing);
    expect(find.text('בחר'), findsOneWidget);
    expect(find.text('ממתין'), findsNWidgets(5));
  });

  testWidgets('AC-2.10: an empty plate asks staff first', (tester) async {
    await openDaniBoard(tester);
    await tester.tap(find.text('סיימתי'));
    await tester.pumpAndSettle();
    expect(find.text('הצלחת ריקה'), findsOneWidget);

    await tester.tap(find.text('חזרה ללוח'));
    await tester.pumpAndSettle();
    expect(choiceBoard, findsOneWidget);

    await tester.tap(find.text('סיימתי'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('כן, לשמור'));
    await tester.pumpAndSettle();
    expect(choiceBoard, findsNothing);
    expect(find.text('בחר'), findsOneWidget);
  });

  testWidgets('AC-2.11: system back and a short staff tap do nothing', (
    tester,
  ) async {
    await openDaniBoard(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('staffExitButton')));
    await tester.pumpAndSettle();
    expect(choiceBoard, findsOneWidget);
    expect(find.text('אפשרויות צוות'), findsNothing);
  });

  testWidgets('FR-2.9: the board staff menu has no "skip"', (tester) async {
    await openDaniBoard(tester);
    await holdStaffButton(tester);
    expect(find.text('אפשרויות צוות'), findsOneWidget);
    expect(find.text('דלג על השטיפה'), findsNothing);
    expect(find.text('חזרה לרשימה'), findsOneWidget);
  });

  testWidgets('AC-2.12: staff "back to list" keeps the child at the meal; '
      'a card tap reopens the board', (tester) async {
    await openDaniBoard(tester);
    await tester.tap(tile('rice'));
    await tester.pumpAndSettle();
    await leaveBoard(tester);
    expect(choiceBoard, findsNothing);
    expect(find.text('בארוחה'), findsOneWidget);

    // FR-2.10: tapping the card opens the board directly, no washing again.
    await tester.tap(find.text('דני'));
    await tester.pumpAndSettle();
    expect(choiceBoard, findsOneWidget);
    expect(find.text('שלב 1 מתוך 5'), findsNothing);
    // Nothing was saved, so the plate starts empty.
    expect(find.bySemanticsLabel(RegExp('^בצלחת')), findsNothing);
  });

  testWidgets('AC-2.13: a child who chose opens nothing', (tester) async {
    await openDaniBoard(tester);
    await tester.tap(tile('pasta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('סיימתי'));
    await tester.pumpAndSettle();
    expect(find.text('בחר'), findsOneWidget);

    await tester.tap(find.text('דני'));
    await tester.pumpAndSettle();
    expect(choiceBoard, findsNothing);
    expect(find.text('שלב 1 מתוך 5'), findsNothing);
    // The "after" washing is still available for a child who chose.
    expect(find.text('סיום אכילה ← שטיפת ידיים'), findsOneWidget);
  });
}
