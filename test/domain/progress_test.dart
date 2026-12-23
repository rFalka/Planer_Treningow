import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/progress.dart';
import 'package:planer_treningow/domain/set_result.dart';

StrengthExercise _pullUp({
  int sets = 3,
  IntRange? reps,
  List<int> reserve = const [2],
  double step = 1.25,
  bool perSide = false,
  String name = 'Weighted Pull-up',
}) => StrengthExercise(
  name: name,
  reps: reps ?? IntRange(3, 5),
  sets: sets,
  tracksWeight: true,
  weightStepKg: step,
  reserveTargets: reserve,
  perSide: perSide,
);

SetResult _set(int reps, double? kg, {int? rir = 2, Side? side}) => SetResult(
  measure: Measure.reps,
  value: reps,
  weightKg: kg,
  reserve: rir,
  side: side,
);

CompletedWorkout _workout(
  DateTime day,
  List<SetResult> results, {
  Exercise? exercise,
  String name = 'Weighted Pull-up',
  String workout = 'Poniedziałek',
}) => CompletedWorkout(
  workoutName: workout,
  startedAt: day,
  finishedAt: day.add(const Duration(hours: 1)),
  logs: [ExerciseLog(exerciseName: name, results: results, exercise: exercise)],
);

final _week1 = DateTime(2026, 12, 7, 18);
final _week2 = DateTime(2026, 12, 14, 18);

void main() {
  group('szacowany 1RM', () {
    test('liczy wzorem Epleya z zapasem doliczonym do powtórzeń', () {
      expect(estimateOneRepMax(100, 5), closeTo(116.67, 0.01));
      expect(estimateOneRepMax(100, 3, reserve: 2), estimateOneRepMax(100, 5));
    });

    test('jedno powtórzenie do upadku to sam ciężar', () {
      expect(estimateOneRepMax(140, 1), 140);
    });

    test('ciężar na powtórzenia jest odwrotnością 1RM', () {
      final max = estimateOneRepMax(80, 8);
      expect(weightForReps(max, 8), closeTo(80, 0.001));
      expect(weightForReps(max, 1), max);
    });

    test('odrzuca zero powtórzeń', () {
      expect(
        () => estimateOneRepMax(80, 0),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('poprzedni wynik', () {
    test('bierze ostatni trening z tym samym celem serii', () {
      final today = _pullUp();
      final history = TrainingHistory([
        _workout(_week1, [_set(4, 20)], exercise: _pullUp()),
        // Czwartek ma inny zakres, więc nie jest punktem odniesienia.
        _workout(
          _week2,
          [_set(8, 10)],
          exercise: _pullUp(reps: IntRange(8, 10)),
          workout: 'Czwartek',
        ),
      ]);

      final previous = history.previousFor(today)!;
      expect(previous.isComparable, isTrue);
      expect(previous.date, _week1);
      expect(previous.resultFor(0)!.weightKg, 20);
    });

    test('gdy plan ma dziś więcej serii, dodatkowe idą za ostatnią', () {
      // Tygodnie 1–2 miały 2 serie, od tygodnia 3 są 3.
      final history = TrainingHistory([
        _workout(_week1, [
          _set(5, 20),
          _set(5, 22.5),
        ], exercise: _pullUp(sets: 2)),
      ]);
      final previous = history.previousFor(_pullUp())!;
      expect(previous.isComparable, isTrue);
      // Wszystkie serie z tamtego planu były na górze zakresu.
      expect(previous.weightIncreaseKg, 1.25);
      expect(previous.suggestedWeight(1), 23.75);
      expect(previous.resultFor(2)!.weightKg, 22.5);
      expect(previous.suggestedWeight(2), 23.75);
    });

    test('bez pasującego zapisu daje ostatni wynik, ale bez podpowiedzi', () {
      final history = TrainingHistory([
        _workout(_week2, [
          _set(8, 10),
        ], exercise: _pullUp(reps: IntRange(8, 10))),
      ]);

      final previous = history.previousFor(_pullUp())!;
      expect(previous.isComparable, isFalse);
      expect(previous.resultFor(0)!.value, 8);
      expect(previous.suggestedWeight(0), isNull);
    });

    test('wpis bez zapisanego planu traktuje jak inny zapis', () {
      final history = TrainingHistory([
        _workout(_week2, [_set(5, 20)]),
      ]);
      expect(history.previousFor(_pullUp())!.isComparable, isFalse);
    });

    test('rozpoznaje ćwiczenie mimo innej wielkości liter i spacji', () {
      final history = TrainingHistory([
        _workout(
          _week2,
          [_set(5, 20)],
          name: '  weighted  pull-up ',
          exercise: _pullUp(name: 'weighted  pull-up'),
        ),
      ]);
      expect(history.previousFor(_pullUp())!.isComparable, isTrue);
    });

    test('nie ma poprzedniego wyniku dla nowego ćwiczenia', () {
      expect(TrainingHistory([]).previousFor(_pullUp()), isNull);
    });
  });

  group('skok ciężaru', () {
    PreviousPerformance previousOf(List<SetResult> results, {Exercise? plan}) =>
        TrainingHistory([
          _workout(_week1, results, exercise: plan ?? _pullUp()),
        ]).previousFor(_pullUp())!;

    test('gdy wszystkie serie były na górze zakresu z planowanym RIR', () {
      final previous = previousOf([_set(5, 20), _set(5, 20), _set(5, 20)]);
      expect(previous.weightIncreaseKg, 1.25);
      expect(previous.suggestedWeight(1), 21.25);
    });

    test('nie, gdy choć jedna seria była poniżej górnej granicy', () {
      final previous = previousOf([_set(5, 20), _set(5, 20), _set(4, 20)]);
      expect(previous.weightIncreaseKg, isNull);
      expect(previous.suggestedWeight(2), 20);
    });

    test('nie, gdy RIR był niższy niż w planie albo go nie wpisano', () {
      expect(
        previousOf([_set(5, 20), _set(5, 20), _set(5, 20, rir: 1)])
            .weightIncreaseKg,
        isNull,
      );
      expect(
        previousOf([_set(5, 20), _set(5, 20, rir: null), _set(5, 20)])
            .weightIncreaseKg,
        isNull,
      );
    });

    test('RIR wyższy niż w planie nie przeszkadza', () {
      final previous = previousOf([
        _set(5, 20, rir: 3),
        _set(5, 20),
        _set(5, 20),
      ]);
      expect(previous.weightIncreaseKg, 1.25);
    });

    test('porównuje z RIR planu dla każdej serii', () {
      final plan = _pullUp(reserve: [2, 2, 1]);
      final previous = TrainingHistory([
        _workout(_week1, [
          _set(5, 20),
          _set(5, 20),
          _set(5, 20, rir: 1),
        ], exercise: plan),
      ]).previousFor(_pullUp(reserve: [2, 2, 1]))!;
      expect(previous.weightIncreaseKg, 1.25);
    });

    test('nie, gdy poprzednio zabrakło serii', () {
      expect(previousOf([_set(5, 20), _set(5, 20)]).weightIncreaseKg, isNull);
    });

    test('w ćwiczeniu jednostronnym wymaga obu stron każdej serii', () {
      final plan = _pullUp(sets: 1, perSide: true);
      List<SetResult> sides(int right) => [
        _set(5, 10, side: Side.left),
        _set(right, 10, side: Side.right),
      ];
      final today = _pullUp(sets: 1, perSide: true);

      final full = TrainingHistory([_workout(_week1, sides(5), exercise: plan)])
          .previousFor(today)!;
      final weaker = TrainingHistory([
        _workout(_week1, sides(4), exercise: plan),
      ]).previousFor(today)!;

      expect(full.weightIncreaseKg, 1.25);
      expect(weaker.weightIncreaseKg, isNull);
    });
  });

  group('podpowiedź ciężaru w formularzu', () {
    final previous = PreviousPerformance(
      date: _week1,
      log: ExerciseLog(
        exerciseName: 'Squat',
        results: [_set(5, 100), _set(5, 95)],
      ),
      isComparable: true,
      weightIncreaseKg: 2.5,
    );

    test('pierwsza seria: ciężar z poprzedniego razu ze skokiem', () {
      expect(suggestWeight(today: [], setIndex: 0, previous: previous), 102.5);
    });

    test('ciężar docelowy z rozgrzewki ma pierwszeństwo', () {
      expect(
        suggestWeight(
          today: [],
          setIndex: 0,
          previous: previous,
          targetWeightKg: 105,
        ),
        105,
      );
    });

    test('kolejna seria idzie za poprzednim razem, gdy trzymasz się planu', () {
      expect(
        suggestWeight(today: [_set(5, 102.5)], setIndex: 1, previous: previous),
        97.5,
      );
    });

    test('po zmianie ciężaru podpowiada ciężar użytkownika', () {
      expect(
        suggestWeight(today: [_set(5, 110)], setIndex: 1, previous: previous),
        110,
      );
    });

    test('bez historii podpowiada ciężar poprzedniej serii', () {
      expect(suggestWeight(today: [], setIndex: 0), isNull);
      expect(suggestWeight(today: [_set(5, 60)], setIndex: 1), 60);
    });
  });

  group('ćwiczenia z masą ciała', () {
    StrengthExercise dip({bool weight = true}) => StrengthExercise(
      name: 'Dip',
      reps: IntRange(5, 8),
      tracksWeight: weight,
      usesBodyweight: true,
    );
    ExerciseEntry entry(List<SetResult> results, {double? body = 80}) =>
        TrainingHistory([
          CompletedWorkout(
            workoutName: 'A',
            startedAt: _week1,
            finishedAt: _week1.add(const Duration(hours: 1)),
            bodyWeightKg: body,
            logs: [
              ExerciseLog(
                exerciseName: 'Dip',
                exercise: dip(),
                results: results,
              ),
            ],
          ),
        ]).exercises.single.latest;

    test('największy ciężar i 1RM liczą się z masą ciała', () {
      final dips = entry([_set(8, 20, rir: 0), _set(5, 25, rir: 0)]);
      expect(dips.heaviestKg, 105);
      expect(dips.estimatedOneRepMaxKg, estimateOneRepMax(100, 8));
    });

    test('seria bez obciążenia to sama masa ciała', () {
      expect(entry([_set(10, null, rir: 0)]).heaviestKg, 80);
    });

    test('bez masy ciała nie ma czego rysować', () {
      expect(entry([_set(8, 20)], body: null).heaviestKg, isNull);
    });

    test('masa ciała ma własną historię', () {
      CompletedWorkout day(DateTime date, double? body) => CompletedWorkout(
        workoutName: 'A',
        startedAt: date,
        finishedAt: date.add(const Duration(hours: 1)),
        bodyWeightKg: body,
        logs: [
          ExerciseLog(exerciseName: 'Dip', results: [_set(8, null)]),
        ],
      );
      final history = TrainingHistory([
        day(_week1, 81),
        day(_week2, null),
        day(_week2.add(const Duration(days: 2)), 80.5),
      ]);
      expect(history.bodyWeights.map((entry) => entry.kilograms), [80.5, 81]);
      expect(history.latestBodyWeightKg, 80.5);
      expect(TrainingHistory([]).latestBodyWeightKg, isNull);
    });
  });

  group('historia ćwiczenia', () {
    test('zbiera ćwiczenia od ostatnio robionego', () {
      final history = TrainingHistory([
        _workout(_week1, [_set(5, 20)]),
        _workout(_week2, [_set(5, 60)], name: 'Overhead Press'),
        _workout(_week2.add(const Duration(days: 1)), [
          _set(5, 22.5),
        ], name: 'weighted pull-up'),
      ]);

      final exercises = history.exercises;
      expect(exercises.map((summary) => summary.name), [
        'weighted pull-up',
        'Overhead Press',
      ]);
      expect(exercises.first.entries, hasLength(2));
      expect(history.exerciseNamed('WEIGHTED PULL-UP')!.latest.date.day, 15);
    });

    test('największy ciężar i 1RM z najlepszej serii', () {
      final entry = ExerciseEntry(
        date: _week1,
        workoutName: 'A',
        log: ExerciseLog(
          exerciseName: 'Squat',
          results: [_set(8, 100, rir: 2), _set(3, 110, rir: 0)],
        ),
      );
      expect(entry.heaviestKg, 110);
      expect(entry.estimatedOneRepMaxKg, estimateOneRepMax(100, 8, reserve: 2));
    });

    test('ćwiczenie bez ciężaru nie ma czego rysować', () {
      final summary = TrainingHistory([
        _workout(_week1, [_set(10, null)], name: 'Pull-up'),
      ]).exercises.single;
      expect(summary.hasWeights, isFalse);
      expect(summary.latest.estimatedOneRepMaxKg, isNull);
    });
  });
}
