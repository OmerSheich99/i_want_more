import '../models/child_meal_progress.dart';
import '../models/meal_session.dart';
import '../models/meal_type.dart';

/// Storage of meal sessions and per-child progress.
/// Sprint 01 uses [LocalMealRepository]; Firestore can replace it later
/// without touching UI code.
abstract class MealRepository {
  /// The open session for [date] (yyyy-MM-dd) and [type], if any.
  Future<MealSession?> findOpenSession(String date, MealType type);

  Future<void> saveSession(MealSession session);

  /// All saved progress records of one session.
  Future<List<ChildMealProgress>> loadProgress(String sessionId);

  /// Inserts or replaces the record of (sessionId, childId).
  Future<void> saveProgress(ChildMealProgress progress);
}
