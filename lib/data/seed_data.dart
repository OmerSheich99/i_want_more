import 'package:flutter/material.dart';

import '../models/board_item.dart';
import '../models/child.dart';
import '../models/food.dart';
import '../models/handwash_step.dart';
import '../models/meal_type.dart';

/// Fixed seed data for Sprint 01. Names are fictional (PRD F1, NFR-1.9).
/// Management screens for children (FR-04) come in a later sprint.
class SeedData {
  SeedData._();

  /// Fixed order: this is also the order of the cards on the meal screen.
  static const List<Child> children = [
    Child(id: 'c1', name: 'דני'),
    Child(id: 'c2', name: 'נועה'),
    Child(id: 'c3', name: 'יואב'),
    Child(id: 'c4', name: 'מאיה'),
    Child(id: 'c5', name: 'איתי'),
    Child(id: 'c6', name: 'שירה'),
  ];

  /// The 5 fixed handwashing steps (FR-1.6).
  static const List<HandwashStep> handwashSteps = [
    HandwashStep(order: 1, text: 'פותחים את הברז', icon: Icons.water_drop),
    HandwashStep(order: 2, text: 'סבון על הידיים', icon: Icons.soap),
    HandwashStep(order: 3, text: 'משפשפים', icon: Icons.back_hand),
    HandwashStep(order: 4, text: 'שוטפים במים', icon: Icons.wash),
    HandwashStep(order: 5, text: 'מנגבים במגבת', icon: Icons.dry),
  ];

  /// The 9 board foods (PRD F2, section 11). Icons are placeholders until
  /// free-licence photos are added; the name is always shown with them.
  static const List<Food> foods = [
    Food(id: 'bread', nameHe: 'לחם', icon: Icons.bakery_dining),
    Food(id: 'egg', nameHe: 'ביצה', icon: Icons.egg),
    Food(id: 'cheese', nameHe: 'גבינה', icon: Icons.breakfast_dining),
    Food(id: 'meatball', nameHe: 'קציצה', icon: Icons.kebab_dining),
    Food(id: 'rice', nameHe: 'אורז', icon: Icons.rice_bowl),
    Food(id: 'pasta', nameHe: 'פסטה', icon: Icons.dinner_dining),
    Food(id: 'cucumber', nameHe: 'מלפפון', icon: Icons.eco),
    Food(id: 'apple', nameHe: 'תפוח', icon: Icons.spa),
    Food(id: 'banana', nameHe: 'בננה', icon: Icons.brunch_dining),
  ];

  /// Shared fixed layout, row by row; column 0 is the right-hand side (RTL).
  /// Every child's safe board keeps these positions (FR-2.1, NFR-2.4).
  static const List<List<String>> boardLayout = [
    ['bread', 'egg', 'cheese'],
    ['meatball', 'rice', 'pasta'],
    ['cucumber', 'apple', 'banana'],
  ];

  /// Foods that are NOT on a child's safe board (their slot always stays empty).
  static const Map<String, Set<String>> notOnBoard = {
    'c3': {'egg'}, // יואב
    'c4': {'pasta'}, // מאיה
  };

  /// The safe board of one child: the shared layout minus [notOnBoard].
  static List<BoardItem> boardFor(String childId) => [
    for (var row = 0; row < boardLayout.length; row++)
      for (var col = 0; col < boardLayout[row].length; col++)
        if (!(notOnBoard[childId]?.contains(boardLayout[row][col]) ?? false))
          BoardItem(
            childId: childId,
            foodId: boardLayout[row][col],
            row: row,
            col: col,
          ),
  ];

  /// Fixed menu per meal type, the same every day, until the menu screen
  /// (FR-07) exists (PRD F2, section 11).
  static const Map<MealType, Set<String>> menus = {
    MealType.breakfast: {'bread', 'egg', 'cheese', 'cucumber'},
    MealType.lunch: {'bread', 'meatball', 'rice', 'pasta', 'cucumber'},
    MealType.fruit: {'cucumber', 'apple', 'banana'},
  };
}
