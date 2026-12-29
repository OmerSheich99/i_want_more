import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/date_key.dart';
import '../../data/food_repository.dart';
import 'meal_controller.dart';
import 'widgets/plate_item_row.dart';

/// S06 · One child in the active meal, a staff screen (PRD F5, FR-5.2 –
/// FR-5.4, FR-5.10): everything the child got, by round, and how much of it
/// was eaten.
class ChildMealScreen extends StatelessWidget {
  const ChildMealScreen({super.key, required this.childId});

  final String childId;

  @override
  Widget build(BuildContext context) {
    final meal = context.watch<MealController>();
    final session = meal.session;
    if (session == null) {
      // Reached without an open meal (should not happen): go back safely.
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final foods = context.read<FoodRepository>();
    final plates = meal.platesOf(childId);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${meal.childById(childId).name} · ${session.mealType.labelHe}',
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
