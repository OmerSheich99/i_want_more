import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/food_repository.dart';
import 'package:i_want_more/features/choice_board/board_controller.dart';
import 'package:i_want_more/models/food.dart';
import 'package:i_want_more/models/meal_type.dart';

import '../../helpers/menus.dart';

const foods = SeedFoodRepository();

/// A board with a controllable clock.
class Board {
  Board(String childId, MealType type) {
    c = BoardController.forChild(
      foods,
      childId,
      exampleServed(type),
      clock: () => now,
    );
  }

  late final BoardController c;
  DateTime now = DateTime(2026, 12, 14, 12, 30);

  void wait(int ms) => now = now.add(Duration(milliseconds: ms));
  Food food(String id) => foods.foodById(id)!;
  List<String?> get ids => c.slots.map((f) => f?.id).toList();
}

void main() {
  // AC-2.1: Dani at lunch; slot order is row-major, column 0 on the right.
  test('AC-2.1: lunch board shows 5 foods in fixed places, 4 empty', () {
    final b = Board('c1', MealType.lunch);
    expect(b.ids, [
      'bread', null, null, //
      'meatball', 'rice', 'pasta',
      'cucumber', null, null,
    ]);
  });

  // AC-2.2: bread stays top-right at breakfast; the meatball slot is empty.
  test('AC-2.2: positions do not change between meals', () {
    final b = Board('c1', MealType.breakfast);
    expect(b.ids.first, 'bread');
    expect(b.ids[3], isNull);
    expect(b.ids[1], 'egg');
  });

  test('AC-2.3: a food not on the safe board stays empty', () {
    final b = Board('c3', MealType.breakfast);
    expect(b.ids[1], isNull); // egg slot
    expect(b.ids.first, 'bread');
    expect(b.ids[2], 'cheese');
  });

  test('AC-2.4: a tap adds the food to the plate', () {
    final b = Board('c1', MealType.lunch);
    expect(b.c.tapFood(b.food('meatball')), FoodTapResult.added);
    expect(b.c.quantities, {'meatball': 1});
    expect(b.c.isOnPlate('meatball'), isTrue);
  });

  test('AC-2.5: a double tap within a second counts once', () {
    final b = Board('c1', MealType.lunch);
    b.c.tapFood(b.food('meatball'));
    b.wait(400);
    expect(b.c.tapFood(b.food('meatball')), FoodTapResult.ignored);
    expect(b.c.quantityOf('meatball'), 1);
  });

  test('AC-2.6: later taps add up to 3, then only speak', () {
    final b = Board('c1', MealType.lunch);
    b.c.tapFood(b.food('meatball'));
    b.wait(2000);
    expect(b.c.tapFood(b.food('meatball')), FoodTapResult.added);
    expect(b.c.quantityOf('meatball'), 2);
    b.wait(2000);
    b.c.tapFood(b.food('meatball'));
    b.wait(2000);
    expect(b.c.tapFood(b.food('meatball')), FoodTapResult.atMax);
    b.wait(2000);
    expect(b.c.tapFood(b.food('meatball')), FoodTapResult.atMax);
    expect(b.c.quantityOf('meatball'), BoardController.maxPerFood);
  });

  test('AC-2.8: removing from the plate lowers then removes', () {
    final b = Board('c1', MealType.lunch);
    b.c.tapFood(b.food('meatball'));
    b.wait(2000);
    b.c.tapFood(b.food('meatball'));
    b.c.removeOne('meatball');
    expect(b.c.quantityOf('meatball'), 1);
    b.c.removeOne('meatball');
    expect(b.c.isOnPlate('meatball'), isFalse);
    expect(b.c.plateIsEmpty, isTrue);
  });

  test('the plate keeps the order foods were first chosen', () {
    final b = Board('c1', MealType.lunch);
    b.c.tapFood(b.food('rice'));
    b.c.tapFood(b.food('meatball'));
    b.wait(2000);
    b.c.tapFood(b.food('rice'));
    expect(b.c.plate.map((e) => e.food.id), ['rice', 'meatball']);
  });

  test('a food removed and chosen again is added at once', () {
    final b = Board('c1', MealType.lunch);
    b.c.tapFood(b.food('rice'));
    b.c.removeOne('rice');
    b.wait(200);
    expect(b.c.tapFood(b.food('rice')), FoodTapResult.added);
  });
}
