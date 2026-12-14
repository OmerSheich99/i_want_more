import 'package:flutter/material.dart';

import '../features/home/home_screen.dart';
import '../features/kitchen/kitchen_dashboard_screen.dart';
import '../features/meal/meal_children_screen.dart';
import '../features/meal/meal_type_screen.dart';

/// Named routes of the app. Screen IDs follow PRD v1.0 section 10.
class AppRoutes {
  AppRoutes._();

  static const String home = '/'; // S02 staff home
  static const String mealType = '/meal'; // S02a meal selection (F1)
  static const String mealChildren = '/meal/children'; // S03 (F1)
  static const String kitchen = '/kitchen'; // S07 kitchen dashboard (F3)

  static Map<String, WidgetBuilder> get table => {
        home: (_) => const HomeScreen(),
        mealType: (_) => const MealTypeScreen(),
        mealChildren: (_) => const MealChildrenScreen(),
        kitchen: (_) => const KitchenDashboardScreen(),
      };
}
