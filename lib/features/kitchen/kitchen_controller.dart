import 'package:flutter/foundation.dart';

import '../../core/utils/date_key.dart';
import '../../data/child_repository.dart';
import '../../data/food_repository.dart';
import '../../data/meal_repository.dart';
import '../../models/meal_session.dart';
import 'meal_summary.dart';

/// State of the kitchen dashboard while it is open (PRD F3, FR-3.2, FR-3.6,
/// FR-3.10).
/// Read only: it never changes saved data.
class KitchenController extends ChangeNotifier {
  KitchenController({
    required MealRepository mealRepository,
    required ChildRepository childRepository,
    required FoodRepository foodRepository,
    DateTime Function()? clock,
  }) : _meals = mealRepository,
       _children = childRepository,
       _foods = foodRepository,
       _now = clock ?? DateTime.now;

  final MealRepository _meals;
  final ChildRepository _children;
  final FoodRepository _foods;
  final DateTime Function() _now;

  List<MealSession> _sessions = const [];
  String? _selectedId;
  MealSummary? _summary;
  bool _loaded = false;

  /// Today's meals, open and closed, oldest first (FR-3.2, FR-3.10).
  List<MealSession> get sessions => _sessions;

  /// True when there is something to choose between: several meals, or a
  /// meal closed today that can be looked at again.
  bool get showMealChips =>
      _sessions.length > 1 || _sessions.any((s) => !s.isOpen);

  /// Summary of the selected meal; null when there is none (FR-3.2).
  MealSummary? get summary => _summary;

  /// False until the first load finished.
  bool get loaded => _loaded;

  /// Reads today's meals and the selected one's data again (FR-3.6).
  /// Keeps the current selection while it is still there; otherwise selects
  /// the open meal that was opened last. A closed meal is shown only when
  /// staff choose it (FR-3.10).
  Future<void> load() async {
    _sessions = await _meals.loadSessionsOn(dateKey(_now()));
    final keep = _sessions.any((s) => s.id == _selectedId);
    if (!keep) {
      final open = _sessions.where((s) => s.isOpen);
      _selectedId = open.isEmpty ? null : open.last.id;
    }
    await _buildSummary();
  }

  /// Shows another of today's meals (FR-3.2).
  Future<void> select(String sessionId) async {
    if (sessionId == _selectedId || !_sessions.any((s) => s.id == sessionId)) {
      return;
    }
    _selectedId = sessionId;
    await _buildSummary();
  }

  Future<void> _buildSummary() async {
    final id = _selectedId;
    if (id == null) {
      _summary = null;
    } else {
      final session = _sessions.firstWhere((s) => s.id == id);
      _summary = MealSummary.build(
        session: session,
        children: await _children.loadChildren(),
        progress: await _meals.loadProgress(id),
        selections: await _meals.loadSelections(id),
        foods: _foods,
      );
    }
    _loaded = true;
    notifyListeners();
  }
}
