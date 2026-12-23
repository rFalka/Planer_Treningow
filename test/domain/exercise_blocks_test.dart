import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/plan_json.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/exercise_blocks.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/tempo.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';

import '../endurance.dart';

/// Lista zapisana skrótem: „A B:s C:s” to A samodzielnie oraz B i C w bloku s.
List<Exercise> _list(String text) => [
  for (final item in text.split(' '))
    StrengthExercise(
      name: item.split(':').first,
      reps: IntRange.exactly(5),
      group: item.contains(':') ? item.split(':').last : null,
    ),
];

String _text(List<Exercise> exercises) => [
  for (final exercise in exercises)
    exercise.group == null
        ? exercise.name
        : '${exercise.name}:${exercise.group}',
].join(' ');

void main() {
  test('blok to sąsiednie ćwiczenia z tą samą nazwą', () {
    final list = _list('A B:s C:s D E:s');
    expect(list.blockAt(0), (start: 0, end: 1));
    expect(list.blockAt(1), (start: 1, end: 3));
    expect(list.blockAt(2), (start: 1, end: 3));
    expect(list.blockAt(4), (start: 4, end: 5));
  });

  test('zmienia nazwę bloku i rozłącza go', () {
    final list = _list('A B:s C:s');
    expect(_text(list.withBlockNamed(list.blockAt(1), 'x')), 'A B:x C:x');
    expect(_text(list.withBlockNamed(list.blockAt(1), null)), 'A B C');
  });

  test('łączy z następnym, także gdy jedno z nich jest już w bloku', () {
    expect(_text(_list('A B C').joinedWithNext(0, 's')), 'A:s B:s C');
    expect(_text(_list('A B:s C:s').joinedWithNext(0, 's')), 'A:s B:s C:s');
    expect(_text(_list('A:s B:s C').joinedWithNext(1, 's')), 'A:s B:s C:s');
  });

  test('wyjęte ćwiczenie staje za blokiem i go nie rozdziela', () {
    expect(_text(_list('A:s B:s C:s D').takenOutOfBlock(0)), 'B:s C:s A D');
    expect(_text(_list('A:s B:s').takenOutOfBlock(1)), 'A:s B');
  });

  test('cały blok zamienia się miejscami z poprzednim', () {
    final list = _list('A B:s C:s D:t E:t');
    expect(_text(list.withBlockMovedUp(list.blockAt(1))), 'B:s C:s A D:t E:t');
    expect(_text(list.withBlockMovedUp(list.blockAt(3))), 'A D:t E:t B:s C:s');
  });

  group('przeniesienie', () {
    String move(String text, int from, int to) =>
        _text(_list(text).withMovedAmongBlocks(from, to));

    test('do środka bloku dołącza do niego', () {
      expect(move('A B:s C:s', 0, 1), 'B:s A:s C:s');
    });

    test('obok bloku do niego nie dołącza', () {
      expect(move('A B:s C:s', 0, 2), 'B:s C:s A');
    });

    test('w obrębie bloku nic nie zmienia', () {
      expect(move('A:s B:s C:s', 0, 2), 'B:s C:s A:s');
    });

    test('z dala od bloku opuszcza go', () {
      expect(move('A:s B:s C:s D', 0, 3), 'B:s C:s D A');
    });

    test('jedyne ćwiczenie bloku zachowuje jego nazwę', () {
      expect(move('A:s B C', 0, 2), 'B C A:s');
    });

    test('protokół upuszczony w środku bloku staje za nim', () {
      final list = [endurance('10 min', name: 'X'), ..._list('B:s C:s D:s E')];
      expect(_text(list.withMovedAmongBlocks(0, 1)), 'B:s C:s D:s X E');
      expect(_text(list.withMovedAmongBlocks(0, 2)), 'B:s C:s D:s X E');
      expect(_text(list.withMovedAmongBlocks(0, 3)), 'B:s C:s D:s X E');
    });
  });

  test('zmiana bloku nie gubi żadnego parametru ćwiczenia', () {
    const second = Duration(seconds: 1);
    final exercises = <Exercise>[
      StrengthExercise(
        name: 'A',
        reps: IntRange(8, 10),
        tempo: Tempo.parse('20x1'),
        rampUp: RampUp.parse('10 bar', barKg: 15),
        sets: 2,
        rest: second * 60,
        sideRest: second * 30,
        perSide: true,
        startSide: Side.right,
        tracksWeight: true,
        reserveTargets: const [2, 1],
        group: 'stary',
        notes: const ['uwaga'],
      ),
      TimedExercise(
        name: 'B',
        duration: second * 20,
        sets: 2,
        rest: second * 60,
        sideRest: second * 30,
        perSide: true,
        startSide: Side.right,
        tracksWeight: true,
        reserveTargets: const [5],
        group: 'stary',
        notes: const ['uwaga'],
      ),
      DistanceExercise(
        name: 'C',
        lengths: IntRange(2, 3),
        lengthMeters: 15,
        movement: 'Walk',
        sets: 2,
        rest: second * 60,
        sideRest: second * 30,
        perSide: true,
        startSide: Side.right,
        tracksWeight: true,
        reserveTargets: const [1],
        group: 'stary',
        notes: const ['uwaga'],
      ),
    ];
    Object json(List<Exercise> exercises) => planToJson(
      TrainingPlan(
        id: 'a',
        name: 'A',
        workouts: [Workout(name: 'A', mainExercises: exercises)],
      ),
    );
    for (final exercise in exercises) {
      final changed = exercise.withGroup('nowy');
      expect(changed.group, 'nowy');
      expect(json([changed.withGroup('stary')]), json([exercise]));
    }
  });

  group('kolejność w superserii', () {
    StrengthExercise exercise(String name, int sets, {String? group = 'S'}) =>
        StrengthExercise(
          name: name,
          reps: IntRange.exactly(5),
          sets: sets,
          group: group,
        );

    test('więcej serii idzie pierwsze, równe zostają w miejscu', () {
      final ordered = [
        exercise('Solo', 2, group: null),
        exercise('Lateral', 2),
        exercise('Reverse Fly', 3),
        exercise('Face Pull', 3, group: 'T'),
        exercise('Curl', 3, group: 'T'),
      ].withSupersetsOrdered();
      expect(ordered.map((exercise) => exercise.name), [
        'Solo',
        'Reverse Fly',
        'Lateral',
        'Face Pull',
        'Curl',
      ]);
    });

    test('trening ustawia superserie sam, rozgrzewki nie rusza', () {
      final workout = Workout(
        name: 'A',
        warmUp: [exercise('Krótka', 1), exercise('Długa', 2)],
        mainExercises: [exercise('Lateral', 2), exercise('Reverse Fly', 3)],
      );
      expect(workout.steps.map((step) => step.exercise.name), [
        'Krótka',
        'Długa',
        'Reverse Fly',
        'Lateral',
      ]);
    });

    test('różnica serii większa niż 1 jest zgłaszana', () {
      expect([exercise('A', 3), exercise('B', 2)].supersetSetsProblem, isNull);
      expect(
        [exercise('A', 4), exercise('B', 2)].supersetSetsProblem,
        'Superseria „S”: liczba serii może się różnić najwyżej o 1 '
        '(A: 4, B: 2).',
      );
      expect(
        [
          exercise('A', 4, group: null),
          exercise('B', 1, group: null),
        ].supersetSetsProblem,
        isNull,
      );
    });
  });
}
