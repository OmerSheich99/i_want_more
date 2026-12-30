import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/date_key.dart';
import '../../data/available_foods.dart';
import '../../data/food_repository.dart';
import '../../models/saved_plate.dart';
import '../../models/served_foods.dart';
import 'meal_controller.dart';
import 'widgets/plate_item_row.dart';
import 'widgets/replace_dialog.dart';

/// S06 · One child in the active meal, a staff screen (PRD F5, FR-5.2 –
/// FR-5.4, FR-5.7 – FR-5.11): everything the child got, by round, how much of
/// it was eaten, and replacing a food.
class ChildMealScreen extends StatefulWidget {
  const ChildMealScreen({super.key, required this.childId});

  final String childId;

  @override
  State<ChildMealScreen> createState() => _ChildMealScreenState();
}

class _ChildMealScreenState extends State<ChildMealScreen> {
  /// Fires when the next "undo" has to disappear (AC-5.15).
  Timer? _undoTimer;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Timers may stand still in the background: check the time again.
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  /// Rebuilds when the first of the shown "undo" buttons runs out.
  void _scheduleUndoEnd(Iterable<Duration> timesLeft) {
    _undoTimer?.cancel();
    _undoTimer = timesLeft.isEmpty
        ? null
        : Timer(
            timesLeft.reduce((a, b) => a < b ? a : b),
            () => setState(() {}),
          );
  }

  /// FR-5.7 – FR-5.9: asks for a reason and another food, and saves both.
  Future<void> _replace(PlateItem item) async {
    if (ModalRoute.of(context)?.isCurrent != true) return; // double tap
    final meal = context.read<MealController>();
    final foods = context.read<FoodRepository>();
    final session = meal.session;
    if (session == null) return;
    final food = item.selection;
    final chosen = await askReplacement(
      context,
      foodName: foods.foodById(food.foodId)?.nameHe ?? 'מאכל לא מוכר',
      options: [
        for (final b in availableFoods(
          foods,
          widget.childId,
          ServedFoods(menu: foods.menuFor(session.mealType)),
        ))
          if (b.foodId != food.foodId) ?foods.foodById(b.foodId),
      ],
    );
    if (chosen == null) return;
    await meal.replaceFood(
      food.id,
      foodId: chosen.foodId,
      quantity: chosen.quantity,
      reason: chosen.reason,
    );
  }

  @override
  Widget build(BuildContext context) {
    final meal = context.watch<MealController>();
    final session = meal.session;
    if (session == null) {
      // Reached without an open meal (should not happen): go back safely.
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final foods = context.read<FoodRepository>();
    final plates = meal.platesOf(widget.childId);
    final undo = {
      for (final p in plates)
        for (final i in p.items)
          i.selection.id: ?meal.undoTimeLeft(i.selection.id),
    };
    _scheduleUndoEnd(undo.values);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${meal.childById(widget.childId).name} · ${session.mealType.labelHe}',
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            for (final plate in plates) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'סבב ${plate.round} · ${hourMinute(plate.savedAt)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (plate.items.isEmpty)
                const Text('אין פירוט', style: TextStyle(fontSize: 18)),
              for (final item in plate.items) ...[
                PlateItemRow(
                  key: ValueKey('item_${item.selection.id}'),
                  item: item,
                  foods: foods,
                  onAmount: (a) => meal.tapAmount(item.selection.id, a),
                  onReplace: () => _replace(item),
                  onUndo: undo.containsKey(item.selection.id)
                      ? () => meal.undoReplacement(item.selection.id)
                      : null,
                ),
                const SizedBox(height: 8),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
