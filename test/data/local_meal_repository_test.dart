import 'package:flutter_test/flutter_test.dart';
import 'package:i_want_more/data/local_meal_repository.dart';
import 'package:i_want_more/models/child_meal_progress.dart';
import 'package:i_want_more/models/meal_session.dart';
import 'package:i_want_more/models/meal_type.dart';
import 'package:i_want_more/models/selection.dart';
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

Selection sel(String sessionId, String childId, String foodId, int qty) =>
    Selection(
      id: '$sessionId-$childId-$foodId',
      sessionId: sessionId,
      childId: childId,
      foodId: foodId,
      quantity: qty,
      createdAt: DateTime(2026, 12, 14, 12, 30),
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

  test('F1 progress records without F2 fields still load', () async {
    final repo = await repoWith({
      LocalMealRepository.progressKey:
          '[{"sessionId":"s1","childId":"c1","status":"atMeal"}]',
    });
    final p = (await repo.loadProgress('s1')).single;
    expect(p.choseAt, isNull);
    expect(p.refused, isFalse);
    expect(p.canOpenBoard, isTrue);
  });

  // FR-2.11: selections round-trip; AC-2.15: a repeated save does not duplicate.
  test('selections are replaced per (session, child), not appended', () async {
    final repo = await repoWith({});
    await repo.saveSelections('s1', 'c1', [
      sel('s1', 'c1', 'meatball', 2),
      sel('s1', 'c1', 'rice', 1),
    ]);
    await repo.saveSelections('s1', 'c2', [sel('s1', 'c2', 'pasta', 1)]);
    await repo.saveSelections('s2', 'c1', [sel('s2', 'c1', 'bread', 1)]);
    // Same child saved again: replaces, does not add.
    await repo.saveSelections('s1', 'c1', [
      sel('s1', 'c1', 'meatball', 2),
      sel('s1', 'c1', 'rice', 1),
    ]);

    final s1 = await repo.loadSelections('s1');
    expect(s1, hasLength(3));
    final dani = {
      for (final x in s1.where((x) => x.childId == 'c1')) x.foodId: x.quantity,
    };
    expect(dani, {'meatball': 2, 'rice': 1});
    expect(s1.first.round, 1);
    expect(s1.first.status, SelectionStatus.selected);
  });

  // AC-2.16: corrupted selections never crash.
  test('corrupted selections are treated as empty', () async {
    final repo = await repoWith({LocalMealRepository.selectionsKey: '[1,2,'});
    expect(await repo.loadSelections('s1'), isEmpty);
    await repo.saveSelections('s1', 'c1', [sel('s1', 'c1', 'rice', 1)]);
    expect(await repo.loadSelections('s1'), hasLength(1));
  });

  // PRD F3, FR-3.8: closing keeps the session with its closing time.
  test('a closed session keeps its closing time', () async {
    final repo = await repoWith({});
    await repo.saveSession(
      session.copyWith(
        status: MealSessionStatus.closed,
        closedAt: DateTime(2026, 12, 14, 13, 5),
      ),
    );
    final saved = (await repo.loadSessionsOn('2026-12-14')).single;
    expect(saved.isOpen, isFalse);
    expect(saved.closedAt, DateTime(2026, 12, 14, 13, 5));
  });

  test('sessions saved before F3 load without a closing time', () async {
    final repo = await repoWith({
      LocalMealRepository.sessionsKey:
          '[{"id":"s1","date":"2026-12-14","mealType":"lunch",'
          '"status":"open","openedAt":"2026-12-14T12:00:00.000"}]',
    });
    final saved = (await repo.loadSessionsOn('2026-12-14')).single;
    expect(saved.closedAt, isNull);
    expect(saved.isOpen, isTrue);
  });

  // PRD F3, FR-3.2: the dashboard reads all of today's meals, oldest first.
  test('loadSessionsOn returns only that day, oldest first', () async {
    final repo = await repoWith({});
    MealSession s(String id, String date, int hour, MealType type) =>
        MealSession(
          id: id,
          date: date,
          mealType: type,
          status: MealSessionStatus.open,
          openedAt: DateTime.parse(
            '${date}T${hour.toString().padLeft(2, '0')}:00:00',
          ),
        );
    await repo.saveSession(s('lunch', '2026-12-14', 12, MealType.lunch));
    await repo.saveSession(s('breakfast', '2026-12-14', 8, MealType.breakfast));
    await repo.saveSession(s('yesterday', '2026-12-13', 12, MealType.lunch));

    final today = await repo.loadSessionsOn('2026-12-14');
    expect(today.map((x) => x.id), ['breakfast', 'lunch']);
    expect(await repo.loadSessionsOn('2026-12-15'), isEmpty);
  });
}
