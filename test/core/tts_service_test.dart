import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/core/services/tts_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_tts');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<String> spoken;
  late Completer<bool> voiceReady;

  setUp(() {
    spoken = [];
    voiceReady = Completer();
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isLanguageAvailable') return voiceReady.future;
      if (call.method == 'speak') {
        final args = call.arguments;
        spoken.add(args is Map ? args['text'] as String : args as String);
      }
      return 1;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('a stop() also cancels speech that is still being prepared', () async {
    final tts = FlutterTtsService();
    final old = tts.speak('old');
    await tts.stop();
    voiceReady.complete(true);
    await old;
    expect(spoken, isEmpty);

    await tts.speak('new');
    expect(spoken, ['new']);
  });

  test('AC-4.20: without a Hebrew voice nothing is said, no error', () async {
    voiceReady.complete(false);
    await FlutterTtsService().speak('עוד צלחת');
    expect(spoken, isEmpty);
  });
}
