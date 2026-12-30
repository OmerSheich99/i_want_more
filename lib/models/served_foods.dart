/// What a meal can serve right now: the menu of its day without the foods that
/// ran out (PRD F6, section 11).
class ServedFoods {
  const ServedFoods({this.menu = const {}, this.soldOut = const {}});

  /// Ids of the foods on the menu; empty when the menu is not set.
  final Set<String> menu;

  /// Ids of the foods marked "sold out" in the open meal.
  final Set<String> soldOut;

  bool has(String foodId) => menu.contains(foodId) && !soldOut.contains(foodId);
}
