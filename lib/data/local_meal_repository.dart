import 'package:shared_preferences/shared_preferences.dart';

import '../models/child_meal_progress.dart';
import '../models/meal_session.dart';
import '../models/meal_type.dart';
import '../models/selection.dart';
import 'json_list_store.dart';
import 'meal_repository.dart';

/// [MealRepository] stored on the device only, as JSON in shared_preferences
/// (PRD F1, FR-1.14, NFR-1.9;
/// PRD F2, FR-2.11, NFR-2.9; PRD F3, FR-3.8, FR-3.9;
/// PRD F5, FR-5.14; PRD F6, FR-6.13). Nothing is sent to a server.
///
/// Empty or corrupted stored data never crashes the app: it is treated as
/// "no data" (AC-1.16).
class LocalMealRepository implements MealRepository {
  LocalMealRepository(SharedPreferences prefs) : _store = JsonListStore(prefs);

  static const String sessionsKey = 'meal_sessions_v1';
  static const String progressKey = 'meal_progress_v1';
  static const String selectionsKey = 'meal_selections_v1';

  final JsonListStore _store;

  @override
  Future<MealSession?> findOpenSession(String date, MealType type) async {
    for (final s in _store.read(sessionsKey, MealSession.fromJson)) {
      if (s.date == date && s.mealType == type && s.isOpen) return s;
    }
    return null;
  }

  @override
  Future<List<MealSession>> loadSessionsOn(String date) async =>
      _store
          .read(sessionsKey, MealSession.fromJson)
          .where((s) => s.date == date)
          .toList()
        ..sort((a, b) => a.openedAt.compareTo(b.openedAt));

  @override
  Future<void> saveSession(MealSession session) async {
    final all =
        _store
            .read(sessionsKey, MealSession.fromJson)
            .where((s) => s.id != session.id)
            .toList()
          ..add(session);
    await _store.write(sessionsKey, all.map((s) => s.toJson()));
  }

  @override
  Future<MealSession?> updateSession(
    String id,
    MealSession Function(MealSession stored) change,
  ) async {
    final all = _store.read(sessionsKey, MealSession.fromJson);
    final i = all.indexWhere((s) => s.id == id);
    if (i < 0) return null;
    all[i] = change(all[i]);
    await _store.write(sessionsKey, all.map((s) => s.toJson()));
    return all[i];
  }

  @override
  Future<List<ChildMealProgress>> loadProgress(String sessionId) async => _store
      .read(progressKey, ChildMealProgress.fromJson)
      .where((p) => p.sessionId == sessionId)
      .toList();

  @override
  Future<void> saveProgress(ChildMealProgress progress) async {
    final all =
        _store
            .read(progressKey, ChildMealProgress.fromJson)
            .where(
              (p) =>
                  !(p.sessionId == progress.sessionId &&
                      p.childId == progress.childId),
            )
            .toList()
          ..add(progress);
    await _store.write(progressKey, all.map((p) => p.toJson()));
  }

  @override
  Future<List<Selection>> loadSelections(String sessionId) async => _store
      .read(selectionsKey, Selection.fromJson)
      .where((x) => x.sessionId == sessionId)
      .toList();

  @override
  Future<void> saveSelections(
    String sessionId,
    String childId,
    List<Selection> selections, {
    required int round,
  }) async {
    assert(selections.every((x) => x.round == round));
    final all =
        _store
            .read(selectionsKey, Selection.fromJson)
            .where(
              (x) =>
                  !(x.sessionId == sessionId &&
                      x.childId == childId &&
                      x.round == round),
            )
            .toList()
          ..addAll(selections);
    await _store.write(selectionsKey, all.map((x) => x.toJson()));
  }

  @override
  Future<void> updateSelections({
    List<Selection> save = const [],
    Set<String> removeIds = const {},
  }) async {
    final pending = {for (final x in save) x.id: x};
    final all = [
      for (final x in _store.read(selectionsKey, Selection.fromJson))
        if (!removeIds.contains(x.id)) pending.remove(x.id) ?? x,
      ...pending.values,
    ];
    await _store.write(selectionsKey, all.map((x) => x.toJson()));
  }
}
