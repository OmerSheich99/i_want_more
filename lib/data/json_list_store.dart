import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lists of records stored as JSON in shared_preferences, for the local
/// repositories. Empty or corrupted stored data never crashes the app.
class JsonListStore {
  const JsonListStore(this._prefs);

  final SharedPreferences _prefs;

  /// Reads a JSON list. Records that cannot be parsed are skipped;
  /// an unreadable list is treated as empty.
  List<T> read<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    try {
      final raw = _prefs.getString(key);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final result = <T>[];
      for (final item in decoded) {
        try {
          result.add(fromJson(Map<String, dynamic>.from(item as Map)));
        } catch (e) {
          debugPrint('JsonListStore: skipped bad record in $key: $e');
        }
      }
      return result;
    } catch (e) {
      debugPrint('JsonListStore: unreadable $key, treated as empty: $e');
      return [];
    }
  }

  Future<void> write(String key, Iterable<Map<String, dynamic>> items) =>
      _prefs.setString(key, jsonEncode(items.toList()));
}
