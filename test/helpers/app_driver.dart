/// Shared helpers that drive the whole app in widget tests (F1 and F2).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/core/services/tts_service.dart';
import 'package:i_want_more/features/handwash/handwash_screen.dart';
import 'package:i_want_more/features/handwash/widgets/staff_exit_button.dart';
import 'package:i_want_more/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'menus.dart';

/// Records what would be read aloud.
class FakeTts implements TtsService {
  final List<String> spoken = [];

  /// The text being read now; null after [stop]. Speech never ends by itself
  /// here, so a test sees whether it was stopped.
  String? current;

  @override
  Future<void> speak(String text) async {
    spoken.add(text);
    current = text;
  }

  @override
  Future<void> stop() async => current = null;
}

/// Starts the app on stored data and continues today's lunch (S03). A meal
/// without a menu for today gets the example one (PRD F6).
Future<FakeTts> openStoredLunch(
  WidgetTester tester, {
  Size size = const Size(1280, 800),
  DateTime Function()? clock,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await setExampleMenus((clock ?? DateTime.now)());
  final tts = FakeTts();
  await tester.pumpWidget(
    IWantMoreApp(
      // A new app each time, also twice in one test (a restart).
      key: UniqueKey(),
      prefs: await SharedPreferences.getInstance(),
      tts: tts,
      clock: clock,
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('ארוחה'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('צהריים'));
  await tester.pumpAndSettle();
  return tts;
}

Future<FakeTts> openLunchAndTap(WidgetTester tester, String childName) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await setExampleMenus(DateTime.now());
  final tts = FakeTts();
  await tester.pumpWidget(
    IWantMoreApp(prefs: await SharedPreferences.getInstance(), tts: tts),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('ארוחה'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('צהריים'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(childName));
  await tester.pumpAndSettle();
  return tts;
}

/// Taps "next" and waits past the double-tap lock.
Future<void> tapNext(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump(HandwashScreen.tapLock + const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
}

Future<void> holdStaffButton(WidgetTester tester) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byKey(const ValueKey('staffExitButton'))),
  );
  await tester.pump(
    StaffExitButton.holdDuration + const Duration(milliseconds: 100),
  );
  await gesture.up();
  await tester.pumpAndSettle();
}

/// The choice board (F2) is on screen.
final Finder choiceBoard = find.text('הצלחת שלי');

/// Leaves the choice board through the staff button without saving, so the
/// child stays "at the meal" (PRD F2, FR-2.9).
Future<void> leaveBoard(WidgetTester tester) async {
  await holdStaffButton(tester);
  await tester.tap(find.text('חזרה לרשימה'));
  await tester.pumpAndSettle();
}

/// Runs the whole "before" sequence for the child on screen and returns to S03.
Future<void> finishBefore(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tapNext(tester, 'הבא');
  }
  await tapNext(tester, 'סיימתי'); // -> choice board
  await leaveBoard(tester); // -> S03, child at the meal
}

/// Runs the whole "before" sequence and stays on the choice board (F2).
Future<void> washToBoard(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tapNext(tester, 'הבא');
  }
  await tapNext(tester, 'סיימתי');
}
