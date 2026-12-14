import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../meal/meal_controller.dart';

/// S05 · Choice board of one child. TEMPORARY placeholder until F2 is built:
/// it only lets the flow continue back to the meal children screen.
class ChoiceBoardScreen extends StatelessWidget {
  const ChoiceBoardScreen({super.key, required this.childId});

  final String childId;

  @override
  Widget build(BuildContext context) {
    final child = context.read<MealController>().childById(childId);
    return PopScope(
      canPop: false, // child mode
      child: Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'לוח הבחירה של ${child.name}',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text('בבנייה (F2)', style: TextStyle(fontSize: 20)),
              const SizedBox(height: 24),
              SizedBox(
                width: 240,
                height: AppTheme.minChildTile,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('סיימתי', style: TextStyle(fontSize: 34)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
