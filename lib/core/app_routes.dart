import 'package:flutter/material.dart';

import '../features/choice_board/choice_board_screen.dart';
import '../features/handwash/handwash_screen.dart';
import '../features/home/home_screen.dart';
import '../features/kitchen/kitchen_dashboard_screen.dart';
import '../features/meal/child_meal_screen.dart';
import '../features/meal/meal_children_screen.dart';
import '../features/meal/meal_type_screen.dart';
import '../features/menu/daily_menu_screen.dart';

/// Named routes of the app. Screen IDs follow PRD v1.0 section 10.
class AppRoutes {
  AppRoutes._();

  static const String home = '/'; // S02 staff home
  static const String mealType = '/meal'; // S02a meal selection (F1)
  static const String mealChildren = '/meal/children'; // S03 (F1)
  static const String handwash = '/handwash'; // S04, args: HandwashArgs (F1)
  static const String choiceBoard = '/choice-board'; // S05, args: childId (F2)
  static const String childMeal = '/meal/child'; // S06, args: childId (F5)
  static const String kitchen = '/kitchen'; // S07 kitchen dashboard (F3)
  static const String dailyMenu = '/menu'; // S12, args: DailyMenuArgs? (F6)

  static Map<String, WidgetBuilder> get table => {
    home: (_) => const HomeScreen(),
    mealType: (_) => const MealTypeScreen(),
    mealChildren: (_) => const MealChildrenScreen(),
    kitchen: (_) => const KitchenDashboardScreen(),
  };

  /// Routes that need arguments.
  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    final args = settings.arguments;
    return switch (settings.name) {
      handwash when args is HandwashArgs => MaterialPageRoute(
        settings: settings,
        builder: (_) => HandwashScreen(args: args),
      ),
      choiceBoard when args is String => MaterialPageRoute(
        settings: settings,
        builder: (_) => ChoiceBoardScreen(childId: args),
      ),
      childMeal when args is String => MaterialPageRoute(
        settings: settings,
        builder: (_) => ChildMealScreen(childId: args),
      ),
      dailyMenu => MaterialPageRoute(
        settings: settings,
        builder: (_) => DailyMenuScreen(
          args: args is DailyMenuArgs ? args : const DailyMenuArgs(),
        ),
      ),
      _ => null,
    };
  }
}
