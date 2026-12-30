import '../models/child_meal_progress.dart';
import '../models/meal_session.dart';
import '../models/meal_type.dart';
import '../models/selection.dart';

/// Storage of meal sessions and per-child progress.
/// Sprint 01 uses [LocalMealRepository]; Firestore can replace it later
/// without touching UI code.
abstract class MealRepository {
  /// The open session for [date] (yyyy-MM-dd) and [type], if any.
  Future<MealSession?> findOpenSession(String date, MealType type);

  Future<void> saveSession(MealSession session);

  /// Changes the stored session [id] and returns the new one; null if it is
  /// not stored. [change] gets the record as it is stored now, so closing the
  /// meal and marking a food "sold out" never undo each other (PRD F6, FR-6.9).
  Future<MealSession?> updateSession(
    String id,
    MealSession Function(MealSession stored) change,
  );

  /// All sessions of [date] (yyyy-MM-dd), open and closed, oldest first
  /// (PRD F3, FR-3.2, FR-3.10).
  Future<List<MealSession>> loadSessionsOn(String date);

  /// All saved progress records of one session.
  Future<List<ChildMealProgress>> loadProgress(String sessionId);

  /// Inserts or replaces the record of (sessionId, childId).
  Future<void> saveProgress(ChildMealProgress progress);

  /// All saved selections of one session (PRD F2, FR-2.11).
  Future<List<Selection>> loadSelections(String sessionId);

  /// Replaces the selections of ([sessionId], [childId], [round]) with
  /// [selections]; other rounds are never touched (PRD F4, FR-4.4, NFR-4.5).
  /// Replacing (not appending) makes a repeated save harmless (AC-2.15).
  Future<void> saveSelections(
    String sessionId,
    String childId,
    List<Selection> selections, {
    required int round,
  });

  /// Changes several selections in ONE write (PRD F5, section 11): saves each
  /// of [save] by its id, in place or at the end, and removes [removeIds].
  /// A replacement and its undo touch two records; an app that stops in the
  /// middle leaves either all of the change or none of it.
  Future<void> updateSelections({
    List<Selection> save = const [],
    Set<String> removeIds = const {},
  });
}
