import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/child_meal_progress.dart';
import '../models/meal_session.dart';
import '../models/meal_type.dart';
import '../models/selection.dart';
import 'meal_repository.dart';

/// [MealRepository] stored on the device only, as JSON in shared_preferences
/// (PRD F1, FR-1.14, NFR-1.9;
/// PRD F2, FR-2.11, NFR-2.9; PRD F3, FR-3.8, FR-3.9;
/// PRD F5, FR-5.14). Nothing is sent to a server.
///
/// Empty or corrupted stored data never crashes the app: it is treated as
/// "no data" (AC-1.16).
class LocalMealRepository implements MealRepository {
  LocalMealRepository(this._prefs);

  static const String sessionsKey = 'meal_sessions_v1';
  static const String progressKey = 'meal_progress_v1';
  static const String selectionsKey = 'meal_selections_v1';

  final SharedPreferences _prefs;

  @override
  Future<MealSession?> findOpenSession(String date, MealType type) async {
    for (final s in _readList(sessionsKey, MealSession.fromJson)) {
      if (s.date == date && s.mealType == type && s.isOpen) return s;
    }
    return null;
  }

  @override
  Future<List<MealSession>> loadSessionsOn(String date) async =>
      _readList(
          sessionsKey,
          MealSession.fromJson,
        ).where((s) => s.date == date).toList()
        ..sort((a, b) => a.openedAt.compareTo(b.openedAt));

  @override
  Future<void> saveSession(MealSession session) async {
    final all = _readList(
      sessionsKey,
      MealSession.fromJson,
    ).where((s) => s.id != session.id).toList()..add(session);
    await _writeList(sessionsKey, all.map((s) => s.toJson()));
  }

  @override
  Future<List<ChildMealProgress>> loadProgress(String sessionId) async =>
      _readList(
        progressKey,
        ChildMealProgress.fromJson,
      ).where((p) => p.sessionId == sessionId).toList();

  @override
  Future<void> saveProgress(ChildMealProgress progress) async {
    final all =
        _readList(progressKey, ChildMealProgress.fromJson)
            .where(
              (p) =>
                  !(p.sessionId == progress.sessionId &&
                      p.childId == progress.childId),
            )
            .toList()
          ..add(progress);
    await _writeList(progressKey, all.map((p) => p.toJson()));
  }

  @override
  Future<List<Selection>> loadSelections(String sessionId) async => _readList(
    selectionsKey,
    Selection.fromJson,
  ).where((x) => x.sessionId == sessionId).toList();

  @override
  Future<void> saveSelections(
    String sessionId,
    String childId,
    List<Selection> selections, {
    required int round,
  }) async {
    assert(selections.every((x) => x.round == round));
    final all =
        _readList(selectionsKey, Selection.fromJson)
            .where(
              (x) =>
                  !(x.sessionId == sessionId &&
                      x.childId == childId &&
                      x.round == round),
            )
            .toList()
          ..addAll(selections);
    await _writeList(selectionsKey, all.map((x) => x.toJson()));
  }

  @override
  Future<void> updateSelections({
    List<Selection> save = const [],
    Set<String> removeIds = const {},
  }) async {
    final pending = {for (final x in save) x.id: x};
    final all = [
      for (final x in _readList(selectionsKey, Selection.fromJson))
        if (!removeIds.contains(x.id)) pending.remove(x.id) ?? x,
      ...pending.values,
    ];
    await _writeList(selectionsKey, all.map((x) => x.toJson()));
  }

  /// Reads a JSON list. Records that cannot be parsed are skipped;
  /// an unreadable list is treated as empty.
  List<T> _readList<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final result = <T>[];
      for (final item in decoded) {
        try {
          result.add(fromJson(Map<String, dynamic>.from(item as Map)));
        } catch (e) {
          debugPrint('LocalMealRepository: skipped bad record in $key: $e');
        }
      }
      return result;
    } catch (e) {
      debugPrint('LocalMealRepository: unreadable $key, treated as empty: $e');
      return [];
    }
  }

  Future<void> _writeList(String key, Iterable<Map<String, dynamic>> items) =>
      _prefs.setString(key, jsonEncode(items.toList()));
}
