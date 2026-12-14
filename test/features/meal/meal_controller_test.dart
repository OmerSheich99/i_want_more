import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/child_repository.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/features/meal/meal_controller.dart';
import 'package:i_want_more/models/child_meal_progress.dart';
import 'package:i_want_more/models/handwash_step.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MealController> newController() async => MealController(
  mealRepository: LocalMealRepository(await SharedPreferences.getInstance()),
  childRepository: const SeedChildRepository(),
  clock: () => DateTime(2026, 12, 14, 12, 30),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('AC-1.1: opening a meal shows all 6 children as waiting', () async {
    final c = await newController();
    await c.openMeal(MealType.lunch);

    expect(c.session?.mealType, MealType.lunch);
    expect(c.children, hasLength(6));
    expect(
      c.children.every(
        (ch) => c.progressOf(ch.id).status == MealProgressStatus.waiting,
      ),
      isTrue,
    );
    expect(c.doneCount, 0);
  });

  test('AC-1.2: re-opening the same meal continues it', () async {
    final c = await newController();
    await c.openMeal(MealType.lunch);
    final firstId = c.session!.id;
    await c.completeHandwash('c1', HandwashPhase.before);

    await c.openMeal(MealType.breakfast);
    expect(c.session!.id, isNot(firstId));

    await c.openMeal(MealType.lunch);
    expect(c.session!.id, firstId);
    expect(c.progressOf('c1').status, MealProgressStatus.atMeal);
  });

  test(
    'before -> atMeal, after -> done, with timestamps and counter',
    () async {
      final c = await newController();
      await c.openMeal(MealType.lunch);

      await c.completeHandwash('c2', HandwashPhase.before);
      expect(c.progressOf('c2').status, MealProgressStatus.atMeal);
      expect(c.progressOf('c2').washedBeforeAt, isNotNull);
      expect(c.progressOf('c2').canStartAfter, isTrue);

      await c.completeHandwash('c2', HandwashPhase.after);
      expect(c.progressOf('c2').status, MealProgressStatus.done);
      expect(c.progressOf('c2').washedAfterAt, isNotNull);
      expect(c.doneCount, 1);
    },
  );

  test('AC-1.9 / AC-1.15: skips are recorded per phase', () async {
    final c = await newController();
    await c.openMeal(MealType.lunch);

    await c.completeHandwash('c1', HandwashPhase.before, skipped: true);
    expect(c.progressOf('c1').status, MealProgressStatus.atMeal);
    expect(c.progressOf('c1').skippedBefore, isTrue);

    await c.completeHandwash('c1', HandwashPhase.after, skipped: true);
    expect(c.progressOf('c1').status, MealProgressStatus.done);
    expect(c.progressOf('c1').skippedAfter, isTrue);
  });

  test('AC-1.14: invalid transitions are ignored', () async {
    final c = await newController();
    await c.openMeal(MealType.lunch);

    // "after" for a waiting child does nothing.
    await c.completeHandwash('c3', HandwashPhase.after);
    expect(c.progressOf('c3').status, MealProgressStatus.waiting);

    await c.completeHandwash('c3', HandwashPhase.before);
    await c.completeHandwash('c3', HandwashPhase.after);
    // "before" again for a done child does nothing.
    await c.completeHandwash('c3', HandwashPhase.before);
    expect(c.progressOf('c3').status, MealProgressStatus.done);
  });

  test('AC-1.11: statuses survive an app restart', () async {
    final first = await newController();
    await first.openMeal(MealType.lunch);
    await first.completeHandwash('c1', HandwashPhase.before);
    await first.completeHandwash('c2', HandwashPhase.before);
    await first.completeHandwash('c3', HandwashPhase.before);
    await first.completeHandwash('c3', HandwashPhase.after);

    final second = await newController(); // same stored prefs, new controller
    await second.openMeal(MealType.lunch);
    expect(second.progressOf('c1').status, MealProgressStatus.atMeal);
    expect(second.progressOf('c2').status, MealProgressStatus.atMeal);
    expect(second.progressOf('c3').status, MealProgressStatus.done);
    expect(second.doneCount, 1);
  });
}
