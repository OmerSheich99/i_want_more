import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/food_repository.dart';
import 'package:i_want_more/data/seed_data.dart';
import 'package:i_want_more/models/board_item.dart';
import 'package:i_want_more/models/meal_type.dart';

import '../helpers/menus.dart';

void main() {
  const repo = SeedFoodRepository();

  test('every board position is inside 3x3 and used once per child', () {
    for (final child in SeedData.children) {
      final board = repo.boardFor(child.id);
      final slots = board.map((b) => b.slotIndex).toList();
      expect(slots.toSet(), hasLength(slots.length), reason: child.name);
      for (final b in board) {
        expect(b.row, inInclusiveRange(0, BoardItem.size - 1));
        expect(b.col, inInclusiveRange(0, BoardItem.size - 1));
        expect(repo.foodById(b.foodId), isNotNull, reason: b.foodId);
      }
    }
  });

  test('every menu food exists', () {
    for (final type in MealType.values) {
      for (final id in exampleMenus[type]!) {
        expect(repo.foodById(id), isNotNull, reason: '$type: $id');
      }
    }
  });

  // FR-2.1 / NFR-2.4: a food has the same position for every child that has it.
  test('a food keeps the same position on every child board', () {
    final positions = <String, int>{};
    for (final child in SeedData.children) {
      for (final b in repo.boardFor(child.id)) {
        expect(positions.putIfAbsent(b.foodId, () => b.slotIndex), b.slotIndex);
      }
    }
  });

  // AC-2.3 setup: Yoav has no egg, Maya has no pasta, Dani has all 9.
  test('personal safe boards leave out the listed foods', () {
    Set<String> foods(String id) =>
        repo.boardFor(id).map((b) => b.foodId).toSet();
    expect(foods('c1'), hasLength(9));
    expect(foods('c3').contains('egg'), isFalse);
    expect(foods('c4').contains('pasta'), isFalse);
  });

  // AC-2.1 setup: the lunch menu.
  test('lunch menu matches the PRD', () {
    expect(exampleMenus[MealType.lunch], {
      'bread',
      'meatball',
      'rice',
      'pasta',
      'cucumber',
    });
  });

  // PRD F3, NFR-3.4: kitchen totals follow the fixed board order.
  test('board order lists every food once, row by row', () {
    expect(repo.boardOrder, [
      'bread', 'egg', 'cheese', //
      'meatball', 'rice', 'pasta',
      'cucumber', 'apple', 'banana',
    ]);
    for (final id in repo.boardOrder) {
      expect(repo.foodById(id), isNotNull, reason: id);
    }
  });
}
