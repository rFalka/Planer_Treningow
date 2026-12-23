import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/history_repository.dart';
import 'package:planer_treningow/data/json_file_store.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/workout_session.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_variant.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/exercise.dart';

import '../client_results.dart';

CompletedWorkout _workout(String name, DateTime startedAt) => CompletedWorkout(
  workoutName: name,
  startedAt: startedAt,
  finishedAt: startedAt.add(const Duration(minutes: 50)),
  logs: [
    ExerciseLog(
      exerciseName: 'Squat',
      results: [
        SetResult(measure: Measure.reps, value: 8, weightKg: 62.5, reserve: 2),
        SetResult(measure: Measure.reps, value: 7, weightKg: 60),
      ],
    ),
    ExerciseLog(
      exerciseName: 'Plank',
      results: [SetResult(measure: Measure.seconds, value: 20)],
    ),
  ],
);

void main() {
  late Directory directory;
  late HistoryRepository repository;

  setUp(() {
    final temporary = Directory.systemTemp.createTempSync('historia_');
    addTearDown(() => temporary.deleteSync(recursive: true));
    // Podkatalog jeszcze nie istnieje, tak jak przy pierwszym uruchomieniu.
    directory = Directory('${temporary.path}/historia');
    repository = StoredHistoryRepository(
      JsonFileStore(() async => directory),
      unfinished: JsonFileStore(
        () async => Directory('${temporary.path}/w_toku'),
      ),
    );
  });

  group('trening w toku', () {
    final workout = Workout(
      name: 'A',
      mainExercises: [
        StrengthExercise(name: 'Squat', reps: IntRange.exactly(5), sets: 2),
      ],
    );
    SavedSession saved(int sets) {
      final session = WorkoutSession(
        workout: workout,
        startedAt: DateTime(2026, 12, 19),
      );
      for (var i = 0; i < sets; i++) {
        session.logSet(0, SetResult(measure: Measure.reps, value: 5));
      }
      return (session: session, stepIndex: 0, savedAt: DateTime(2026, 12, 19));
    }

    test('ostatni zapis zastępuje poprzedni', () async {
      expect(await repository.loadUnfinished(), isNull);
      await repository.saveUnfinished(saved(1));
      await repository.saveUnfinished(saved(2));
      final loaded = await repository.loadUnfinished();
      expect(loaded?.session.completedSets, 2);
    });

    test('nie trafia do historii i znika po usunięciu', () async {
      await repository.saveUnfinished(saved(1));
      expect(await repository.loadAll(), isEmpty);
      await repository.discardUnfinished();
      expect(await repository.loadUnfinished(), isNull);
      // Drugie usunięcie nie jest błędem.
      await repository.discardUnfinished();
    });

    test('uszkodzony zapis zgłasza raz, a potem go nie ma', () async {
      await repository.saveUnfinished(saved(1));
      File('${directory.parent.path}/w_toku/trening.json')
          .writeAsStringSync('{"startedAt": "wczoraj"');
      await expectLater(
        repository.loadUnfinished(),
        throwsA(isA<StorageException>()),
      );
      expect(await repository.loadUnfinished(), isNull);
    });
  });

  test('przy pierwszym uruchomieniu historia jest pusta', () async {
    expect(await repository.loadAll(), isEmpty);
  });

  test('odczytuje dokładnie to, co zapisano', () async {
    final start = DateTime(2026, 12, 15, 18, 30);
    await repository.add(_workout('A', start));

    final loaded = (await repository.loadAll()).single;
    expect(loaded.workoutName, 'A');
    expect(loaded.startedAt, start);
    expect(loaded.duration, const Duration(minutes: 50));
    expect(loaded.logs.map((log) => log.exerciseName), ['Squat', 'Plank']);
    expect(loaded.logs.first.results.map((result) => result.summary), [
      '8 powt. × 62,5 kg · RIR 2',
      '7 powt. × 60 kg',
    ]);
  });

  test('zapamiętuje strony i liczy serię jako obie strony', () async {
    SetResult side(Side side, int reps) => SetResult(
      measure: Measure.reps,
      value: reps,
      weightKg: 12.5,
      side: side,
    );
    final start = DateTime(2026, 12, 19, 18);
    await repository.add(
      CompletedWorkout(
        workoutName: 'A',
        startedAt: start,
        finishedAt: start.add(const Duration(minutes: 40)),
        logs: [
          ExerciseLog(
            exerciseName: 'Lunge',
            results: [
              side(Side.left, 10),
              side(Side.right, 9),
              side(Side.left, 8),
            ],
          ),
        ],
      ),
    );
    final loaded = (await repository.loadAll()).single;
    final log = loaded.logs.single;
    expect(log.results.map((result) => result.side), [
      Side.left,
      Side.right,
      Side.left,
    ]);
    // Druga seria ma na razie tylko jedną stronę.
    expect([for (var i = 0; i < 3; i++) log.setNumber(i)], [1, 1, 2]);
    expect(loaded.totalSets, 2);
  });

  test('zapamiętuje rozpis ćwiczenia z dnia treningu', () async {
    final start = DateTime(2026, 12, 19, 18);
    final pullUp = StrengthExercise(
      name: 'Weighted Pull-up',
      reps: IntRange(3, 5),
      sets: 5,
      tracksWeight: true,
      weightStepKg: 1.25,
      reserveTargets: const [2, 2, 2, 1, 1],
    );
    await repository.add(
      CompletedWorkout(
        workoutName: 'A',
        startedAt: start,
        finishedAt: start.add(const Duration(minutes: 40)),
        bodyWeightKg: 80.5,
        logs: [
          ExerciseLog(
            exerciseName: pullUp.name,
            exercise: pullUp,
            results: [SetResult(measure: Measure.reps, value: 5, weightKg: 20)],
          ),
        ],
      ),
    );
    final loaded = (await repository.loadAll()).single;
    expect(loaded.bodyWeightKg, 80.5);
    final planned = loaded.logs.single.exercise!;
    expect(planned.hasSameSetsAs(pullUp), isTrue);
    expect(planned.weightStepKg, 1.25);
    expect(planned.reserveTargets, [2, 2, 2, 1, 1]);
  });

  test('zapamiętuje serię do upadku i lżejszy tydzień', () async {
    final start = DateTime(2026, 12, 19, 18);
    await repository.add(
      CompletedWorkout(
        workoutName: 'A · lżejszy tydzień',
        startedAt: start,
        finishedAt: start.add(const Duration(minutes: 40)),
        variant: WorkoutVariant.lighter,
        logs: [
          ExerciseLog(
            exerciseName: 'Bench Press',
            results: [
              SetResult(
                measure: Measure.reps,
                value: 9,
                weightKg: 80,
                toFailure: true,
              ),
              SetResult(measure: Measure.reps, value: 5, weightKg: 80),
            ],
          ),
        ],
      ),
    );

    final loaded = (await repository.loadAll()).single;
    expect(loaded.variant, WorkoutVariant.lighter);
    final results = loaded.logs.single.results;
    expect(results.first.toFailure, isTrue);
    expect(results.first.reserve, 0);
    expect(results.last.toFailure, isFalse);
  });

  test('pamięta ulgę po przerwie', () async {
    final start = DateTime(2026, 12, 21, 12);
    ExerciseLog log(String name, {double? relief}) => ExerciseLog(
      exerciseName: name,
      relief: relief,
      results: [SetResult(measure: Measure.reps, value: 8, weightKg: 80)],
    );
    await repository.add(
      CompletedWorkout(
        workoutName: 'A',
        startedAt: start,
        finishedAt: start.add(const Duration(hours: 1)),
        logs: [log('Squat', relief: 0.125), log('Row')],
      ),
    );
    final logs = (await repository.loadAll()).single.logs;
    expect([for (final log in logs) log.relief], [0.125, null]);
  });

  test('czyta lżejszy tydzień zapisany przez wersję 0.2.2', () {
    final json = completedWorkoutToJson(_workout('A', DateTime(2026, 12, 19)))
      ..['lighter'] = true;

    expect(completedWorkoutFromJson(json).variant, WorkoutVariant.lighter);
  });

  test('usuwa wybrany trening z historii', () async {
    await repository.add(_workout('starszy', DateTime(2026, 12, 1)));
    await repository.add(_workout('nowszy', DateTime(2026, 12, 8)));

    final older = (await repository.loadAll()).last;
    await repository.remove(older);

    expect((await repository.loadAll()).map((workout) => workout.workoutName), [
      'nowszy',
    ]);
  });

  test('zgłasza zmianę po zapisie i po usunięciu', () async {
    var changes = 0;
    final listening = repository.changes.listen((_) => changes++);
    addTearDown(listening.cancel);
    final workout = _workout('A', DateTime(2026, 12, 1));
    await repository.add(workout);
    await pumpEventQueue();
    expect(changes, 1);
    await repository.remove(workout);
    await pumpEventQueue();
    expect(changes, 2);
  });

  test('układa treningi od najnowszego', () async {
    await repository.add(_workout('starszy', DateTime(2026, 12, 1)));
    await repository.add(_workout('nowszy', DateTime(2026, 12, 8)));
    await repository.add(_workout('środkowy', DateTime(2026, 12, 4)));

    final names = (await repository.loadAll()).map((w) => w.workoutName);
    expect(names, ['nowszy', 'środkowy', 'starszy']);
  });

  test('pomija pliki tymczasowe po przerwanym zapisie', () async {
    await repository.add(_workout('A', DateTime(2026, 12, 1)));
    File('${directory.path}/trening-1.json.tmp').writeAsStringSync('{"wor');
    expect(await repository.loadAll(), hasLength(1));
  });

  test('komentarz zastępuje wpis zamiast dodawać drugi', () async {
    final workout = _workout('A', DateTime(2026, 12, 14, 18));
    await repository.add(workout);
    await repository.add(workout.withComment('  Bark bolał \n'));
    final saved = await repository.loadAll();
    expect(saved.single.comment, 'Bark bolał');
    await repository.add(saved.single.withComment(''));
    expect((await repository.loadAll()).single.comment, isEmpty);
  });

  test('pamięta, który trening z planu trenera to był', () async {
    final workout = workoutFrom(
      receivedPlan(),
      'B',
      DateTime(2026, 12, 16, 18),
    );
    await repository.add(workout);
    final assigned = (await repository.loadAll()).single.assigned!;
    expect(assigned.planId, 'plan-trenera');
    expect(assigned.planName, 'Siła');
    expect(assigned.workoutName, 'B');
    expect(assigned.trainer, 'Jan Kubasiak');
  });

  group('uszkodzony plik', () {
    final contents = {
      'ucięty': '{"workoutName":',
      'bez dat': '{"workoutName": "A"}',
      'z datą, która nie jest datą': jsonEncode({
        'workoutName': 'A',
        'startedAt': 'wczoraj',
        'finishedAt': 'dzisiaj',
      }),
      'z nieznanym pomiarem': jsonEncode({
        'workoutName': 'A',
        'startedAt': '2026-12-15T18:00:00Z',
        'finishedAt': '2026-12-15T19:00:00Z',
        'logs': [
          {
            'exerciseName': 'Squat',
            'results': [
              {'measure': 'kalorie', 'value': 5},
            ],
          },
        ],
      }),
    };

    for (final MapEntry(key: name, value: content) in contents.entries) {
      test('$name nie blokuje reszty historii', () async {
        await repository.add(_workout('dobry', DateTime(2026, 12, 1)));
        final file = File('${directory.path}/trening-1.json')
          ..writeAsStringSync(content);

        expect((await repository.loadAll()).single.workoutName, 'dobry');
        final damaged = await repository.loadDamaged();
        expect(damaged.single.name, 'trening-1');
        expect(damaged.single.error.message, contains('trening-1.json'));
        // Sam z siebie nic nie znika; usuwa dopiero użytkownik.
        expect(file.existsSync(), isTrue);

        await repository.deleteDamaged(damaged.single);
        expect(await repository.loadDamaged(), isEmpty);
        expect(await repository.loadAll(), hasLength(1));
      });
    }
  });

  test('zgłasza błąd, gdy nie da się zapisać', () async {
    // W miejscu katalogu stoi zwykły plik.
    File(directory.path).writeAsStringSync('');
    await expectLater(
      repository.add(_workout('A', DateTime(2026, 12, 1))),
      throwsA(isA<StorageException>()),
    );
  });
}
