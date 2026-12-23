import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/assistant_signals.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/progress.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/workout_variant.dart';

final _start = DateTime(2026, 10, 5, 18);

StrengthExercise _squat({bool isolation = false, String name = 'Squat'}) =>
    StrengthExercise(
      name: name,
      reps: IntRange(5, 8),
      sets: 3,
      reserveTargets: const [2],
      tracksWeight: true,
      isIsolation: isolation,
    );

SetResult _set(int reps, double kg, int? rir, {bool toFailure = false}) =>
    SetResult(
      measure: Measure.reps,
      value: reps,
      weightKg: kg,
      reserve: rir,
      toFailure: toFailure,
    );

CompletedWorkout _day(
  int day,
  List<SetResult> results, {
  StrengthExercise? exercise,
  bool lighter = false,
  double? relief,
}) {
  final planned = exercise ?? _squat();
  final date = _start.add(Duration(days: day));
  return CompletedWorkout(
    workoutName: 'Nogi',
    startedAt: date,
    finishedAt: date.add(const Duration(hours: 1)),
    variant: lighter ? WorkoutVariant.lighter : null,
    logs: [
      ExerciseLog(
        exerciseName: planned.name,
        exercise: planned,
        relief: relief,
        results: results,
      ),
    ],
  );
}

/// Trzy serie po [reps] powtórzeń z [kg] przy RIR [rir].
List<SetResult> _sets(int reps, double kg, int rir) => [
  for (var set = 0; set < 3; set++) _set(reps, kg, rir),
];

/// Treningi co 3–4 dni od dnia 0: [load] podaje ciężar w kolejnym treningu.
List<CompletedWorkout> _block(
  int count,
  double Function(int index) load, {
  StrengthExercise? exercise,
}) => [
  for (var index = 0; index < count; index++)
    _day(index * 7 ~/ 2, _sets(8, load(index), 2), exercise: exercise),
];

List<AssistantSignal> _signals(
  List<CompletedWorkout> workouts, {
  SignalFinder finder = const SignalFinder(),
}) => finder.after(workouts.last, TrainingHistory(workouts));

void main() {
  group('zastój', () {
    test('4 tygodnie bez wzrostu szacunku daje sygnał', () {
      final signals = _signals(_block(10, (_) => 100));

      expect(signals.single.kind, SignalKind.plateau);
      expect(signals.single.message, startsWith('Squat: szacunek 1RM'));
      expect(signals.single.message, contains('od 4 tygodni'));
      expect(signals.single.suggestsLighterWeek, isTrue);
    });

    test('rosnący ciężar to nie zastój', () {
      expect(_signals(_block(10, (index) => 100 + index * 1.25)), isEmpty);
    });

    test('za mało treningów na ocenę', () {
      expect(_signals(_block(4, (_) => 100)), isEmpty);
    });

    test('ćwiczenia izolowane i lżejszy tydzień nie dają sygnałów', () {
      expect(
        _signals(_block(10, (_) => 100, exercise: _squat(isolation: true))),
        isEmpty,
      );
      final workouts = _block(10, (_) => 100);
      final lighter = _day(36, _sets(8, 90, 4), lighter: true);
      expect(_signals([...workouts, lighter]), isEmpty);
    });
  });

  group('spadek', () {
    test('dwa treningi z rzędu ponad 5% poniżej szacunku', () {
      final workouts = [
        ..._block(6, (index) => 100 + index * 1.25),
        _day(21, _sets(8, 92.5, 2)),
        _day(24, _sets(8, 92.5, 2)),
      ];

      final signal = _signals(workouts).single;

      expect(signal.kind, SignalKind.decline);
      expect(signal.message, contains('poniżej szacunku 1RM'));
    });

    test('jeden słabszy trening to jeszcze nie spadek', () {
      final workouts = [
        ..._block(6, (index) => 100 + index * 1.25),
        _day(21, _sets(8, 92.5, 2)),
      ];

      expect(_signals(workouts), isEmpty);
    });

    test('RIR w dwóch treningach stale poniżej planu', () {
      final workouts = [
        ..._block(3, (index) => 100 + index * 2.5),
        _day(11, _sets(8, 107.5, 1)),
        _day(14, _sets(8, 110, 0)),
      ];

      final signal = _signals(workouts).single;

      expect(signal.kind, SignalKind.decline);
      expect(signal.message, contains('RIR średnio o 1,5 niższy niż w planie'));
    });
  });

  test('plan od trenera: do omówienia, bez lżejszego tygodnia', () {
    final signal = _signals(
      _block(10, (_) => 100),
      finder: const SignalFinder(reader: SignalReader.client),
    ).single;

    expect(signal.message, endsWith('Do omówienia z trenerem.'));
    expect(signal.suggestsLighterWeek, isFalse);
  });

  group('sygnały z całego tygodnia', () {
    List<AssistantSignal> weekly(
      List<CompletedWorkout> history,
      int lastWorkouts,
    ) => const SignalFinder(
      reader: SignalReader.trainer,
    ).afterAll(history.reversed.take(lastWorkouts), TrainingHistory(history));

    test('u trenera są bez rad dla podopiecznego', () {
      final signal = weekly(_block(10, (_) => 100), 1).single;
      expect(signal.kind, SignalKind.plateau);
      expect(signal.exerciseName, 'Squat');
      expect(signal.message, isNot(contains('trenerem')));
      expect(signal.suggestsLighterWeek, isFalse);
    });

    test('o ćwiczeniu mówi tylko ostatni trening, w którym było', () {
      final plateau = _block(10, (_) => 100);
      expect(weekly(plateau, 3), hasLength(1));

      // Spadek z przedostatniego treningu wyjaśnił się w ostatnim.
      final recovered = [
        ..._block(6, (index) => 100 + index * 1.25),
        _day(21, _sets(8, 92.5, 2)),
        _day(24, _sets(8, 92.5, 2)),
        _day(26, _sets(8, 108.75, 2)),
      ];
      expect(weekly(recovered.sublist(0, 8), 2), hasLength(1));
      expect(weekly(recovered, 3), isEmpty);
    });

    test('zbiera sygnały o różnych ćwiczeniach z różnych dni', () {
      final squat = _block(10, (_) => 100);
      final bench = [
        for (final workout in _block(
          10,
          (_) => 80,
          exercise: _squat(name: 'Bench'),
        ))
          CompletedWorkout(
            workoutName: 'Góra',
            startedAt: workout.startedAt.add(const Duration(days: 1)),
            finishedAt: workout.finishedAt.add(const Duration(days: 1)),
            logs: workout.logs,
          ),
      ];
      final history = [...squat, ...bench]
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
      expect(weekly(history, 2).map((signal) => signal.exerciseName), {
        'Squat',
        'Bench',
      });
    });
  });

  test('pierwszy trening po przerwie', () {
    final workouts = [
      ..._block(10, (_) => 100),
      _day(45, _sets(8, 95, 2), relief: 0.05),
    ];

    final signal = _signals(workouts).single;

    expect(signal.kind, SignalKind.comeback);
    expect(signal.message, contains('po 14 dniach przerwy'));
    expect(signal.message, contains('o 5% niższe niż przed przerwą'));
    expect(signal.message, contains('Za 7 dni pełne ciężary'));
  });

  group('tygodnie z ulgą po przerwie', () {
    /// 10 treningów bez postępu, 43 dni przerwy i powrót z ulgą.
    final returned = [
      ..._block(10, (_) => 100),
      _day(74, _sets(8, 82.5, 4), relief: 0.175),
      _day(81, _sets(8, 87.5, 4), relief: 0.125),
      _day(88, _sets(8, 92.5, 4), relief: 0.075),
      _day(95, _sets(8, 97.5, 3), relief: 0.025),
    ];

    test('nie dają zastoju ani spadku', () {
      for (final count in [12, 13, 14]) {
        expect(_signals(returned.take(count).toList()), isEmpty);
      }
    });

    test('po nich zastój liczy się od nowa', () {
      List<CompletedWorkout> withFull(int count) => [
        ...returned,
        for (var index = 0; index < count; index++)
          _day(102 + index * 7, _sets(8, 100, 2)),
      ];
      // Cztery tygodnie na tym samym ciężarze co przed przerwą to jeszcze
      // nie zastój.
      expect(_signals(withFull(4)), isEmpty);
      expect(_signals(withFull(6)).single.kind, SignalKind.plateau);
    });

    test('bez ulgi w żadnym ćwiczeniu nie ma sygnału powrotu', () {
      final workouts = [
        ..._block(3, (index) => 100 + index * 2.5),
        _day(30, _sets(8, 105, 2)),
      ];
      expect(_signals(workouts), isEmpty);
    });
  });

  group('kalibracja RIR', () {
    /// Serie z RIR 2 na 100 kg i serie do upadku na tym samym ciężarze,
    /// w których wychodzi [toFailure] powtórzeń.
    List<CompletedWorkout> history(int toFailure) => [
      for (var index = 0; index < 8; index++)
        _day(
          index * 7 ~/ 2,
          index.isEven || index < 2
              ? _sets(5, 100, 2)
              : [
                  _set(5, 100, 2),
                  _set(5, 100, 2),
                  _set(toFailure, 100, null, toFailure: true),
                ],
        ),
    ];

    test('serie do upadku dłuższe niż z RIR: większa poprawka', () {
      final signals = _signals(history(10));
      final calibration = signals.singleWhere(
        (signal) => signal.kind == SignalKind.calibration,
      );

      expect(calibration.suggestedCorrection, 3);
      expect(calibration.message, startsWith('W 3 seriach do upadku'));
      expect(calibration.message, contains('powt. więcej'));
      expect(calibration.message, contains('+3 zamiast +1'));
    });

    test('serie do upadku zgodne z RIR i poprawką: brak sygnału', () {
      // RIR 2 przy 5 powt. i poprawka +1 to 8 powtórzeń do upadku.
      expect(
        _signals(history(8))
            .where((signal) => signal.kind == SignalKind.calibration),
        isEmpty,
      );
    });

    test('pojawia się tylko po treningu z serią do upadku', () {
      final workouts = [...history(10), _day(40, _sets(5, 100, 2))];

      expect(
        _signals(workouts)
            .where((signal) => signal.kind == SignalKind.calibration),
        isEmpty,
      );
    });
  });
}
