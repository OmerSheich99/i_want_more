import 'package:flutter/material.dart';

import '../features/home/home_screen.dart';
import '../features/kitchen/kitchen_dashboard_screen.dart';
import '../features/meal/meal_start_screen.dart';

/// Named routes of the app. Screen IDs follow PRD v1.0 section 10.
class AppRoutes {
  AppRoutes._();

  static const String home = '/'; // S02 staff home
  static const String mealStart = '/meal'; // S02/S03 meal and children (F1)
  static const String kitchen = '/kitchen'; // S07 kitchen dashboard (F3)

  static Map<String, WidgetBuilder> get table => {
        home: (_) => const HomeScreen(),
        mealStart: (_) => const MealStartScreen(),
        kitchen: (_) => const KitchenDashboardScreen(),
      };
}
