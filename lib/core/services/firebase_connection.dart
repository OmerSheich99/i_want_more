import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Connects the app to Firebase. Nothing is stored there yet: all data stays
/// in the local repositories.
///
/// On Android the settings come from `android/app/google-services.json`, which
/// is not in git. `lib/firebase_options.dart` is deliberately not imported, so
/// a fresh clone without these files still builds and runs.
class FirebaseConnection {
  FirebaseConnection._();

  /// Returns whether Firebase was initialized. Never throws: without Firebase
  /// the app keeps working with local storage.
  static Future<bool> connect({
    Future<FirebaseApp> Function() initialize = Firebase.initializeApp,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    try {
      final app = await initialize().timeout(timeout);
      debugPrint('Firebase: initialized (project ${app.options.projectId})');
      return true;
    } catch (e) {
      debugPrint('Firebase: not available, using local storage only ($e)');
      return false;
    }
  }
}
