import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/models/child_meal_progress.dart';
import 'package:i_want_more/models/meal_session.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<LocalMealRepository> repoWith(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return LocalMealRepository(await SharedPreferences.getInstance());
}

final session = MealSession(
  id: 's1',
  date: '2026-12-14',
  mealType: MealType.lunch,
  status: MealSessionStatus.open,
  openedAt: DateTime(2026, 12, 14, 12),
);

void main() {
  test('saves and finds an open session by date and meal type', () async {
    final repo = await repoWith({});
    await repo.saveSession(session);

    expect(
      (await repo.findOpenSession('2026-12-14', MealType.lunch))?.id,
      's1',
    );
    expect(await repo.findOpenSession('2026-12-14', MealType.fruit), isNull);
    expect(await repo.findOpenSession('2026-12-15', MealType.lunch), isNull);
  });

  test('a closed session is not returned as open', () async {
    final repo = await repoWith({});
    await repo.saveSession(session.copyWith(status: MealSessionStatus.closed));
    expect(await repo.findOpenSession('2026-12-14', MealType.lunch), isNull);
  });

  test('progress is upserted per (session, child)', () async {
    final repo = await repoWith({});
    const p = ChildMealProgress(sessionId: 's1', childId: 'c1');
    await repo.saveProgress(p);
    await repo.saveProgress(p.copyWith(status: MealProgressStatus.atMeal));
    await repo.saveProgress(
      const ChildMealProgress(sessionId: 's2', childId: 'c1'),
    );

    final s1 = await repo.loadProgress('s1');
    expect(s1, hasLength(1));
    expect(s1.single.status, MealProgressStatus.atMeal);
  });

  // AC-1.16: corrupted or empty stored data never crashes.
  test('corrupted stored data is treated as empty', () async {
    final repo = await repoWith({
      LocalMealRepository.sessionsKey: '{not json',
      LocalMealRepository.progressKey: '{"a": 1}',
    });
    expect(await repo.findOpenSession('2026-12-14', MealType.lunch), isNull);
    expect(await repo.loadProgress('s1'), isEmpty);

    // Writing after corruption works.
    await repo.saveSession(session);
    expect(await repo.findOpenSession('2026-12-14', MealType.lunch), isNotNull);
  });

  test('a single bad record is skipped, good records are kept', () async {
    final repo = await repoWith({
      LocalMealRepository.progressKey:
          '[{"sessionId":"s1","childId":"c1","status":"atMeal"},'
          '{"sessionId":"s1","childId":"c2","status":"no-such-status"}]',
    });
    final list = await repo.loadProgress('s1');
    expect(list.map((p) => p.childId), ['c1']);
  });
}
