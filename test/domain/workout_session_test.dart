import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/comeback.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';

const _warmUp = 0;
const _squat = 1;
const _plank = 2;

final _start = DateTime(2026, 12, 15, 18);

WorkoutSession _session() => WorkoutSession(
  startedAt: _start,
  workout: Workout(
    name: 'A',
    warmUp: [
      TimedExercise(name: 'Arm Circles', duration: const Duration(seconds: 30)),
    ],
    mainExercises: [
      StrengthExercise(
        name: 'Squat',
        reps: IntRange(6, 8),
        sets: 2,
        tracksWeight: true,
        rampUp: RampUp.parse('10 bar, 6 @ 60%', barKg: 20),
      ),
      TimedExercise(name: 'Plank', duration: const Duration(seconds: 20)),
    ],
  ),
);

SetResult _reps(int value) => SetResult(measure: Measure.reps, value: value);

SetResult _seconds(int value) =>
    SetResult(measure: Measure.seconds, value: value);

Matcher get _throwsState => throwsA(isA<SessionStateException>());

void main() {
  test('zapisuje serie w kolejności i liczy postęp', () {
    final session = _session()
      ..logSet(_squat, _reps(8))
      ..logSet(_squat, _reps(7));

    expect(session.resultsFor(_squat).map((result) => result.value), [8, 7]);
    expect(session.completedSets, 2);
    expect(session.isStepComplete(_squat), isTrue);
    expect(session.isStepComplete(_plank), isFalse);
    // Rozgrzewka niczego nie zapisuje, więc na nią się nie czeka.
    expect(session.isComplete, isFalse);
    session.logSet(_plank, _seconds(20));
    expect(session.isComplete, isTrue);
  });

  test('nie przyjmuje serii ponad plan', () {
    final session = _session()
      ..logSet(_squat, _reps(8))
      ..logSet(_squat, _reps(7));
    expect(() => session.logSet(_squat, _reps(6)), _throwsState);
  });

  test('nie zapisuje wyników rozgrzewki', () {
    final session = _session();
    expect(
      () => session.logSet(
        _warmUp,
        SetResult(measure: Measure.seconds, value: 30),
      ),
      _throwsState,
    );
    expect(session.isStepComplete(_warmUp), isFalse);
  });

  test('odrzucony wynik niczego nie zmienia', () {
    final session = _session();
    expect(
      () => session.logSet(_plank, _reps(5)),
      throwsA(isA<ValidationException>()),
    );
    expect(session.completedSets, 0);
  });

  test('cofa ostatnią serię i pozwala zapisać ją ponownie', () {
    final session = _session()..logSet(_plank, _seconds(15));
    expect(session.undoLastSet(_plank).value, 15);
    session.logSet(_plank, _seconds(20));
    expect(session.resultsFor(_plank).single.value, 20);
  });

  test('nie ma czego cofać, gdy brak serii', () {
    expect(() => _session().undoLastSet(_squat), _throwsState);
  });

  test('lista wyników jest tylko do odczytu', () {
    final session = _session();
    expect(
      () => session.resultsFor(_squat).add(_reps(8)),
      throwsUnsupportedError,
    );
  });

  test('odrzuca numer ćwiczenia spoza treningu', () {
    expect(() => _session().resultsFor(-1), _throwsState);
    expect(() => _session().logSet(3, _reps(8)), _throwsState);
  });

  group('ćwiczenie jednostronne', () {
    WorkoutSession session({Side? startSide}) => WorkoutSession(
      startedAt: _start,
      workout: Workout(
        name: 'A',
        mainExercises: [
          StrengthExercise(
            name: 'Lunge',
            reps: IntRange.exactly(8),
            sets: 2,
            perSide: true,
            startSide: startSide,
          ),
          StrengthExercise(name: 'Squat', reps: IntRange.exactly(5)),
        ],
      ),
    );
    SetResult side(Side side) =>
        SetResult(measure: Measure.reps, value: 8, side: side);

    test('seria to obie strony, w dowolnej kolejności', () {
      final current = session();
      expect(current.startSideFor(0), isNull);
      current.logSet(0, side(Side.right));
      expect(current.pendingSide(0), Side.left);
      expect(current.setsDoneIn(0), 0);
      expect(current.completedSets, 0);
      expect(current.hasResults, isTrue);
      // Po pierwszej stronie następna jest druga, a nie kolejne ćwiczenie.
      expect(current.stepAfterSet(0), 0);

      current.logSet(0, side(Side.left));
      expect(current.pendingSide(0), isNull);
      expect(current.setsDoneIn(0), 1);
      // Kolejna seria domyślnie od tej samej strony co poprzednia.
      expect(current.startSideFor(0), Side.right);

      current
        ..logSet(0, side(Side.left))
        ..logSet(0, side(Side.right));
      expect(current.isStepComplete(0), isTrue);
      expect(current.stepAfterSet(0), 1);
    });

    test('druga strona musi być przeciwna', () {
      final current = session()..logSet(0, side(Side.left));
      expect(() => current.logSet(0, side(Side.left)), _throwsState);
    });

    test('strona początkowa z planu obowiązuje w każdej serii', () {
      final current = session(startSide: Side.left);
      expect(current.startSideFor(0), Side.left);
      expect(() => current.logSet(0, side(Side.right)), _throwsState);
      current
        ..logSet(0, side(Side.left))
        ..logSet(0, side(Side.right));
      expect(() => current.logSet(0, side(Side.right)), _throwsState);
    });

    test('cofnięcie usuwa jedną stronę', () {
      final current = session()
        ..logSet(0, side(Side.left))
        ..logSet(0, side(Side.right));
      expect(current.undoLastSet(0).side, Side.right);
      expect(current.pendingSide(0), Side.right);
    });

    test('trening z samą pierwszą stroną da się zakończyć', () {
      final done = (session()..logSet(0, side(Side.left))).finish(_start);
      expect(done.logs.single.results.single.side, Side.left);
      expect(done.totalSets, 1);
    });
  });

  test('nie da się rozpocząć treningu bez ćwiczeń głównych', () {
    expect(
      () => WorkoutSession(
        workout: Workout(name: 'A'),
        startedAt: _start,
      ),
      _throwsState,
    );
  });

  group('serie rozgrzewkowe', () {
    test('ciężar docelowy można ustawić, zmienić i usunąć', () {
      final session = _session();
      expect(session.targetWeightFor(_squat), isNull);
      session.setTargetWeight(_squat, 60);
      session.setTargetWeight(_squat, 62.5);
      expect(session.targetWeightFor(_squat), 62.5);
      session.setTargetWeight(_squat, null);
      expect(session.targetWeightFor(_squat), isNull);
    });

    test('błędny ciężar docelowy nie zastępuje poprzedniego', () {
      final session = _session()..setTargetWeight(_squat, 60);
      expect(
        () => session.setTargetWeight(_squat, 15),
        throwsA(isA<ValidationException>()),
      );
      expect(session.targetWeightFor(_squat), 60);
    });

    test('przy masie ciała cel 0 kg to sama masa ciała', () {
      final session = WorkoutSession(
        workout: Workout(
          name: 'A',
          mainExercises: [
            StrengthExercise(
              name: 'Pull-up',
              reps: IntRange(3, 5),
              tracksWeight: true,
              usesBodyweight: true,
              rampUp: RampUp.parse('4 BW, 3 @ 80%'),
            ),
          ],
        ),
        startedAt: _start,
      )..setTargetWeight(0, 0);
      expect(session.targetWeightFor(0), 0);
      expect(
        () => session.setTargetWeight(0, -5),
        throwsA(isA<ValidationException>()),
      );
      // W zwykłym ćwiczeniu zero dalej nie ma sensu.
      expect(
        () => _session().setTargetWeight(_squat, 0),
        throwsA(isA<ValidationException>()),
      );
    });

    test('ciężar docelowy nie ma ogona z rachunku na ułamkach', () {
      final session = _session()..setTargetWeight(_squat, 100.7 - 40.3);
      expect(session.targetWeightFor(_squat), 60.4);
    });

    test('odhaczenie można cofnąć i nie liczy się ono jako wynik', () {
      final session = _session()..toggleRampSet(_squat, 1);
      expect(session.isRampSetDone(_squat, 0), isFalse);
      expect(session.isRampSetDone(_squat, 1), isTrue);
      expect(session.completedSets, 0);
      session.toggleRampSet(_squat, 1);
      expect(session.isRampSetDone(_squat, 1), isFalse);
    });

    test('odrzuca ćwiczenie bez serii rozgrzewkowych i zły numer serii', () {
      final session = _session();
      expect(() => session.setTargetWeight(_plank, 60), _throwsState);
      expect(() => session.toggleRampSet(_plank, 0), _throwsState);
      expect(() => session.toggleRampSet(_squat, 2), _throwsState);
      expect(() => session.toggleRampSet(_squat, -1), _throwsState);
    });
  });

  group('następny krok', () {
    StrengthExercise exercise(String name, {int sets = 1, String? group}) =>
        StrengthExercise(
          name: name,
          reps: IntRange.exactly(5),
          sets: sets,
          group: group,
        );

    // Kroki: 0 rozgrzewka, 1 A i 2 B w superserii, 3 C.
    WorkoutSession session() => WorkoutSession(
      startedAt: _start,
      workout: Workout(
        name: 'Superseria',
        warmUp: [exercise('Pushups')],
        mainExercises: [
          exercise('A', sets: 3, group: 'S'),
          exercise('B', sets: 2, group: 'S'),
          exercise('C'),
        ],
      ),
    );

    test('w superserii prowadzi na zmianę, aż skończą się serie', () {
      final current = session();
      final order = <int>[];
      var step = 1;
      while (step != 3) {
        order.add(step);
        current.logSet(step, _reps(5));
        step = current.nextStepAfter(step)!;
      }
      // A ma trzy serie, a B dwie.
      expect(order, [1, 2, 1, 2, 1]);
    });

    test('mniej serii na początku superserii nie psuje kolejności', () {
      final current = WorkoutSession(
        startedAt: _start,
        workout: Workout(
          name: 'Superseria',
          mainExercises: [
            exercise('B', sets: 2, group: 'S'),
            exercise('A', sets: 3, group: 'S'),
          ],
        ),
      );
      final names = <String>[];
      int? step = 0;
      while (step != null) {
        names.add(current.workout.steps[step].exercise.name);
        current.logSet(step, _reps(5));
        step = current.nextStepAfter(step);
      }
      expect(names, ['A', 'B', 'A', 'B', 'A']);
    });

    test('bez zapisanych serii idzie po kolei', () {
      final current = session();
      expect(
        [for (var i = 0; i < 4; i++) current.nextStepAfter(i)],
        [1, 2, 3, null],
      );
    });

    test('po serii wraca do tego samego ćwiczenia, aż skończą się serie', () {
      final current = WorkoutSession(
        startedAt: _start,
        workout: Workout(
          name: 'A',
          mainExercises: [exercise('A', sets: 2), exercise('B')],
        ),
      );
      current.logSet(0, _reps(5));
      expect(current.stepAfterSet(0), 0);
      current.logSet(0, _reps(5));
      expect(current.stepAfterSet(0), 1);
      current.logSet(1, _reps(5));
      expect(current.stepAfterSet(1), isNull);
    });

    test('po serii w superserii idzie do drugiego ćwiczenia', () {
      final current = session()..logSet(1, _reps(5));
      expect(current.stepAfterSet(1), 2);
      current
        ..logSet(2, _reps(5))
        ..logSet(2, _reps(5))
        ..logSet(1, _reps(5));
      // B jest skończone, a A ma jeszcze jedną serię.
      expect(current.stepAfterSet(1), 1);
      current.logSet(1, _reps(5));
      expect(current.stepAfterSet(1), 3);
    });

    test('po ostatnim ćwiczeniu nie ma następnego', () {
      final current = session()..logSet(3, _reps(5));
      expect(current.nextStepAfter(3), isNull);
    });
  });

  group('zakończenie', () {
    final end = _start.add(const Duration(minutes: 50));

    test('tworzy wpis bez pominiętych ćwiczeń', () {
      final session = _session()..logSet(_squat, _reps(8));
      final completed = session.finish(end);

      expect(session.isFinished, isTrue);
      expect(completed.workoutName, 'A');
      expect(completed.duration, const Duration(minutes: 50));
      expect(completed.totalSets, 1);
      expect(completed.logs.single.exerciseName, 'Squat');
      // Rozpis z planu pozwala potem porównać ten sam zapis serii.
      expect(completed.logs.single.exercise?.sets, 2);
      expect(completed.bodyWeightKg, isNull);
    });

    test('zapisuje masę ciała z dnia treningu', () {
      final session = _session()
        ..setBodyWeight(80)
        ..logSet(_squat, _reps(8));
      expect(session.finish(end).bodyWeightKg, 80);
    });

    test('odrzuca nierealną masę ciała', () {
      expect(
        () => _session().setBodyWeight(5),
        throwsA(isA<ValidationException>()),
      );
    });

    test('wymaga co najmniej jednej serii', () {
      final session = _session();
      expect(() => session.finish(end), _throwsState);
      expect(session.isFinished, isFalse);
    });

    test('blokuje dalsze zmiany', () {
      final session = _session()
        ..logSet(_squat, _reps(8))
        ..finish(end);
      expect(() => session.logSet(_squat, _reps(8)), _throwsState);
      expect(() => session.undoLastSet(_squat), _throwsState);
      expect(() => session.setTargetWeight(_squat, 60), _throwsState);
      expect(() => session.toggleRampSet(_squat, 0), _throwsState);
      expect(() => session.finish(end), _throwsState);
    });

    test('zapisuje ulgę po przerwie, o ile serie były lżejsze', () {
      double? reliefAfter(double kilograms) {
        final session = _session()
          ..setRelief(_squat, const Relief(reduction: 0.1, fullWeightKg: 100))
          ..logSet(
            _squat,
            SetResult(measure: Measure.reps, value: 8, weightKg: kilograms),
          );
        return session.finish(_start).logs.single.relief;
      }

      expect(reliefAfter(90), 0.1);
      expect(reliefAfter(100), isNull);
    });

    test('udaje się, nawet gdy zegar telefonu się cofnął', () {
      final session = _session()..logSet(_squat, _reps(8));
      final completed = session.finish(
        _start.subtract(const Duration(minutes: 1)),
      );
      expect(completed.duration, Duration.zero);
      expect(completed.startedAt, _start);
      expect(session.isFinished, isTrue);
    });
  });

  group('wpis w historii odrzuca', () {
    final log = ExerciseLog(exerciseName: 'Squat', results: [_reps(8)]);

    test('ćwiczenie bez nazwy lub bez serii', () {
      expect(
        () => ExerciseLog(exerciseName: '', results: [_reps(8)]),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => ExerciseLog(exerciseName: 'Squat', results: const []),
        throwsA(isA<ValidationException>()),
      );
    });

    test('trening bez nazwy lub bez wyników', () {
      CompletedWorkout build(String name, List<ExerciseLog> logs) =>
          CompletedWorkout(
            workoutName: name,
            startedAt: _start,
            finishedAt: _start,
            logs: logs,
          );
      expect(() => build(' ', [log]), throwsA(isA<ValidationException>()));
      expect(() => build('A', []), throwsA(isA<ValidationException>()));
    });
  });
}
