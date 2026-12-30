import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/menus.dart';

Future<void> pumpApp(WidgetTester tester) async {
  // Landscape tablet size.
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await setExampleMenus(DateTime.now());
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(IWantMoreApp(prefs: prefs));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Home is RTL and navigates to the kitchen screen', (
    tester,
  ) async {
    await pumpApp(tester);

    final dir = Directionality.of(tester.element(find.text('ארוחה')));
    expect(dir, TextDirection.rtl);

    await tester.tap(find.text('מטבח'));
    await tester.pumpAndSettle();
    expect(find.text('דשבורד מטבח'), findsOneWidget);
  });

  testWidgets('AC-1.1: lunch opens with all 6 children waiting', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.text('ארוחה'));
    await tester.pumpAndSettle();
    expect(find.text('בוקר'), findsOneWidget);
    expect(find.text('פרי'), findsOneWidget);

    await tester.tap(find.text('צהריים'));
    await tester.pumpAndSettle();

    expect(find.text('צהריים · 0 מתוך 6 סיימו'), findsOneWidget);
    for (final name in ['דני', 'נועה', 'יואב', 'מאיה', 'איתי', 'שירה']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('ממתין'), findsNWidgets(6));
    // No "finished eating" button for waiting children (AC-1.6).
    expect(find.text('סיום אכילה ← שטיפת ידיים'), findsNothing);
  });
}
