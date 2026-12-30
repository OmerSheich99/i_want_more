import 'package:flutter/foundation.dart';

import '../../data/available_foods.dart';
import '../../data/food_repository.dart';
import '../../models/board_item.dart';
import '../../models/food.dart';
import '../../models/served_foods.dart';

/// What a tap on a food did (FR-2.4, FR-2.5).
enum FoodTapResult {
  /// Added to the plate, or its quantity went up. Read the name aloud.
  added,

  /// Already at [BoardController.maxPerFood]. Only read the name aloud.
  atMax,

  /// A repeat within [BoardController.repeatWindow]: counted as the same
  /// choice. Nothing happens, not even speech.
  ignored,
}

/// One food on the plate with its quantity.
class PlateEntry {
  const PlateEntry(this.food, this.quantity);

  final Food food;
  final int quantity;
}

/// State of one child's choice board while it is open (PRD F2, FR-2.1 –
/// FR-2.6, FR-2.12). Nothing here is saved; "done" hands [quantities] to
/// MealController.saveChoice.
class BoardController extends ChangeNotifier {
  BoardController({required List<Food?> slots, DateTime Function()? clock})
    : assert(slots.length == BoardItem.size * BoardItem.size),
      slots = List.unmodifiable(slots),
      _now = clock ?? DateTime.now;

  /// The board of [childId] in a meal that has [served]: a food is shown only
  /// if it is on the child's safe board, on the menu and not sold out;
  /// otherwise its slot stays empty and every other food keeps its place
  /// (FR-2.1, FR-2.2; PRD F6, FR-6.10).
  factory BoardController.forChild(
    FoodRepository foods,
    String childId,
    ServedFoods served, {
    DateTime Function()? clock,
  }) {
    final slots = List<Food?>.filled(BoardItem.size * BoardItem.size, null);
    for (final item in availableFoods(foods, childId, served)) {
      slots[item.slotIndex] = foods.foodById(item.foodId);
    }
    return BoardController(slots: slots, clock: clock);
  }

  static const Duration repeatWindow = Duration(seconds: 1);
  static const int maxPerFood = 3;

  /// Row-major 3x3 slots; null is an empty slot. Slot 0 is the top-right
  /// corner in the RTL layout.
  final List<Food?> slots;
  final DateTime Function() _now;

  /// Plate in the order foods were first chosen.
  final Map<String, PlateEntry> _plate = {};
  final Map<String, DateTime> _lastCounted = {};

  List<PlateEntry> get plate => _plate.values.toList(growable: false);
  bool get plateIsEmpty => _plate.isEmpty;
  bool isOnPlate(String foodId) => _plate.containsKey(foodId);

  /// No food at all is left for the child in this meal (PRD F6, FR-6.10).
  bool get hasNoFood => slots.every((food) => food == null);
  int quantityOf(String foodId) => _plate[foodId]?.quantity ?? 0;

  /// Food id → quantity, for saving (FR-2.7).
  Map<String, int> get quantities => {
    for (final e in _plate.values) e.food.id: e.quantity,
  };

  /// A tap on a food tile (FR-2.4, FR-2.5).
  FoodTapResult tapFood(Food food) {
    final now = _now();
    final last = _lastCounted[food.id];
    if (last != null && now.difference(last) < repeatWindow) {
      return FoodTapResult.ignored;
    }
    final qty = quantityOf(food.id);
    if (qty >= maxPerFood) return FoodTapResult.atMax;
    _lastCounted[food.id] = now;
    _plate[food.id] = PlateEntry(food, qty + 1);
    notifyListeners();
    return FoodTapResult.added;
  }

  /// A tap on a food on the plate removes it once; at 0 it leaves the plate (FR-2.6).
  void removeOne(String foodId) {
    final entry = _plate[foodId];
    if (entry == null) return;
    if (entry.quantity <= 1) {
      _plate.remove(foodId);
      _lastCounted.remove(foodId);
    } else {
      _plate[foodId] = PlateEntry(entry.food, entry.quantity - 1);
    }
    notifyListeners();
  }
}
