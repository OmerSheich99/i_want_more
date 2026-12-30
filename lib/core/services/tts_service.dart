import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Reads short Hebrew texts aloud. Never throws: if no Hebrew voice or no
/// TTS engine is available, calls are silently ignored (PRD F1, FR-1.7).
abstract class TtsService {
  Future<void> speak(String text);
  Future<void> stop();
}

/// Android TTS engine through flutter_tts. Works offline.
class FlutterTtsService implements TtsService {
  FlutterTtsService() : _tts = FlutterTts();

  final FlutterTts _tts;
  Future<bool>? _ready;

  /// Counts requests: a speak() still being prepared is dropped when a newer
  /// speak() or a stop() came in, so it never starts after its screen closed.
  int _request = 0;

  /// Picks a Hebrew voice once. Some engines use the old code "iw".
  Future<bool> _init() async {
    try {
      for (final lang in const ['he-IL', 'iw-IL', 'he']) {
        final available = await _tts.isLanguageAvailable(lang);
        if (available == true || available == 1) {
          await _tts.setLanguage(lang);
          await _tts.setSpeechRate(0.45); // slow and calm
          // "Available" can mean the engine supports Hebrew but its voice
          // data is not downloaded yet; log both for diagnosis.
          final installed = await _tts.isLanguageInstalled(lang);
          debugPrint('TTS: using $lang (voice data installed: $installed)');
          return true;
        }
      }
      debugPrint('TTS: no Hebrew voice available, staying silent');
      return false;
    } catch (e) {
      debugPrint('TTS: init failed, staying silent: $e');
      return false;
    }
  }

  @override
  Future<void> speak(String text) async {
    final request = ++_request;
    if (!await (_ready ??= _init())) return;
    try {
      if (request != _request) return;
      await _tts.stop();
      if (request != _request) return;
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS: speak failed: $e');
    }
  }

  @override
  Future<void> stop() async {
    _request++;
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

/// No-op implementation, used in tests.
class SilentTtsService implements TtsService {
  const SilentTtsService();

  @override
  Future<void> speak(String text) async {}

  @override
  Future<void> stop() async {}
}
