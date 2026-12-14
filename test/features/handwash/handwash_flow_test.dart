import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/core/services/tts_service.dart';
import 'package:i_want_more/features/handwash/handwash_screen.dart';
import 'package:i_want_more/features/handwash/widgets/staff_exit_button.dart';
import 'package:i_want_more/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records what would be read aloud.
class FakeTts implements TtsService {
  final List<String> spoken = [];

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stop() async {}
}

const _steps = [
  'פותחים את הברז',
  'סבון על הידיים',
  'משפשפים',
  'שוטפים במים',
  'מנגבים במגבת',
];

Future<FakeTts> openLunchAndTap(WidgetTester tester, String childName) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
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

void main() {
  testWidgets(
    'AC-1.3: step 1 is shown and read aloud, first stage highlighted',
    (tester) async {
      final tts = await openLunchAndTap(tester, 'נועה');

      expect(find.text('שלב 1 מתוך 5'), findsOneWidget);
      expect(find.text(_steps[0]), findsOneWidget);
      expect(tts.spoken, [_steps[0]]);
      final active = tester.widget<Container>(
        find.byKey(const ValueKey('activeStage')),
      );
      expect((active.child as Text).data, 'שטיפה');
    },
  );

  testWidgets('AC-1.4: no automatic advance', (tester) async {
    await openLunchAndTap(tester, 'נועה');
    await tapNext(tester, 'הבא');
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('שלב 2 מתוך 5'), findsOneWidget);
  });

  testWidgets('AC-1.13: a fast double tap advances one step only', (
    tester,
  ) async {
    await openLunchAndTap(tester, 'נועה');
    await tapNext(tester, 'הבא'); // step 2
    await tester.tap(find.text('הבא'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('הבא'));
    await tester.pumpAndSettle();
    expect(find.text('שלב 3 מתוך 5'), findsOneWidget);
  });

  testWidgets(
    'AC-1.5: "done" on step 5 opens the choice board, child is at meal',
    (tester) async {
      await openLunchAndTap(tester, 'נועה');
      for (var i = 0; i < 4; i++) {
        await tapNext(tester, 'הבא');
      }
      expect(find.text(_steps[4]), findsOneWidget);
      await tapNext(tester, 'סיימתי');

      expect(find.text('לוח הבחירה של נועה'), findsOneWidget);
      await tester.tap(find.text('סיימתי'));
      await tester.pumpAndSettle();
      expect(find.text('בארוחה'), findsOneWidget);
      expect(find.text('ממתין'), findsNWidgets(5));
    },
  );

  testWidgets('AC-1.12: "play again" repeats the current step', (tester) async {
    final tts = await openLunchAndTap(tester, 'נועה');
    await tapNext(tester, 'הבא');
    await tapNext(tester, 'הבא'); // step 3
    await tester.tap(find.byTooltip('השמע שוב'));
    await tester.pumpAndSettle();
    expect(tts.spoken.last, _steps[2]);
    expect(find.text('שלב 3 מתוך 5'), findsOneWidget);
  });

  testWidgets(
    'AC-1.8: system back and a short tap on the staff button do nothing',
    (tester) async {
      await openLunchAndTap(tester, 'נועה');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('staffExitButton')));
      await tester.pumpAndSettle();
      expect(find.text('שלב 1 מתוך 5'), findsOneWidget);
      expect(find.text('אפשרויות צוות'), findsNothing);
    },
  );

  testWidgets('AC-1.10: staff "back to list" leaves the child waiting', (
    tester,
  ) async {
    await openLunchAndTap(tester, 'נועה');
    await holdStaffButton(tester);
    expect(find.text('אפשרויות צוות'), findsOneWidget);
    await tester.tap(find.text('חזרה לרשימה'));
    await tester.pumpAndSettle();
    expect(find.text('ממתין'), findsNWidgets(6));
  });

  testWidgets('AC-1.9: staff "skip" opens the choice board', (tester) async {
    await openLunchAndTap(tester, 'דני');
    await holdStaffButton(tester);
    await tester.tap(find.text('דלג על השטיפה'));
    await tester.pumpAndSettle();
    expect(find.text('לוח הבחירה של דני'), findsOneWidget);
  });
}
