import 'meal_type.dart';

/// The foods of one meal on one day (PRD F6, section 11). At most one exists
/// per [date] and [mealType]; without one the meal is "not set".
class DailyMenu {
  const DailyMenu({
    required this.date,
    required this.mealType,
    required this.foodIds,
  });

  /// Local calendar day, formatted yyyy-MM-dd.
  final String date;
  final MealType mealType;
  final Set<String> foodIds;

  Map<String, dynamic> toJson() => {
    'date': date,
    'mealType': mealType.name,
    'foodIds': foodIds.toList(),
  };

  factory DailyMenu.fromJson(Map<String, dynamic> json) => DailyMenu(
    date: json['date'] as String,
    mealType: MealType.values.byName(json['mealType'] as String),
    foodIds: (json['foodIds'] as List).whereType<String>().toSet(),
  );
}
