import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:i_want_more/main.dart';

void main() {
  testWidgets('Home is RTL and navigates to meal and kitchen screens',
      (WidgetTester tester) async {
    await tester.pumpWidget(const IWantMoreApp());
    await tester.pumpAndSettle();

    final dir = Directionality.of(tester.element(find.text('ארוחה')));
    expect(dir, TextDirection.rtl);

    await tester.tap(find.text('ארוחה'));
    await tester.pumpAndSettle();
    expect(find.text('בבנייה (F1)'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('מטבח'));
    await tester.pumpAndSettle();
    expect(find.text('בבנייה (F3)'), findsOneWidget);
  });
}
