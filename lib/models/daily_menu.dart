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

  factory DailyMenu.fromJson(Map<String, dynamic> json) {
    final date = json['date'] as String;
    // The date is compared and shown, so a damaged one makes a bad record.
    if (!_dateFormat.hasMatch(date)) throw FormatException('Bad date', date);
    return DailyMenu(
      date: date,
      mealType: MealType.values.byName(json['mealType'] as String),
      foodIds: (json['foodIds'] as List).whereType<String>().toSet(),
    );
  }

  static final _dateFormat = RegExp(r'^\d{4}-\d{2}-\d{2}$');
}
