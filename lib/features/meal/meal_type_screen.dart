import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_routes.dart';
import '../../core/widgets/big_nav_button.dart';
import '../../models/meal_type.dart';
import '../menu/daily_menu_screen.dart';
import 'meal_controller.dart';
import 'widgets/no_menu_dialog.dart';

/// S02a · Meal selection (PRD F1, FR-1.1, FR-1.2; PRD F6, FR-6.5: a meal
/// without a menu for today does not open).
class MealTypeScreen extends StatefulWidget {
  const MealTypeScreen({super.key});

  @override
  State<MealTypeScreen> createState() => _MealTypeScreenState();
}

class _MealTypeScreenState extends State<MealTypeScreen> {
  bool _opening = false;

  static const _icons = {
    MealType.breakfast: Icons.free_breakfast,
    MealType.lunch: Icons.restaurant,
    MealType.fruit: Icons.eco,
  };

  Future<void> _open(MealType type) async {
    if (_opening) return; // ignore double taps
    setState(() => _opening = true);
    final opened = await context.read<MealController>().openMeal(type);
    if (!mounted) return;
    setState(() => _opening = false);
    if (opened) {
      Navigator.pushNamed(context, AppRoutes.mealChildren);
    } else if (await askToSetMenu(context, type) && mounted) {
      Navigator.pushNamed(
        context,
        AppRoutes.dailyMenu,
        arguments: DailyMenuArgs(type: type),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('בחירת ארוחה')),
      body: Center(
        child: Wrap(
          spacing: 32,
          runSpacing: 32,
          alignment: WrapAlignment.center,
          children: [
            for (final type in MealType.values)
              BigNavButton(
                icon: _icons[type]!,
                label: type.labelHe,
                onTap: () => _open(type),
              ),
          ],
        ),
      ),
    );
  }
}
