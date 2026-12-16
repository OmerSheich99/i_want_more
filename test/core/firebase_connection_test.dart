import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/core/services/firebase_connection.dart';

void main() {
  test('a failed Firebase start is reported, not thrown', () async {
    final ok = await FirebaseConnection.connect(
      initialize: () async =>
          throw FirebaseException(plugin: 'core', code: 'not-initialized'),
    );
    expect(ok, isFalse);
  });

  test('a Firebase start that hangs gives up after the timeout', () async {
    final ok = await FirebaseConnection.connect(
      initialize: () => Completer<FirebaseApp>().future,
      timeout: const Duration(milliseconds: 10),
    );
    expect(ok, isFalse);
  });
}
