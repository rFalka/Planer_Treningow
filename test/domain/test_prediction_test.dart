import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_model.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/test_prediction.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';

final _start = DateTime(2026, 11, 2, 18);

/// Ciężar, przy którym osoba o 1RM [oneRepMax] i krzywej [k] robi dokładnie
/// [toFailure] powtórzeń do upadku.
double _loadFor(double oneRepMax, int toFailure, {double k = 30}) =>
    oneRepMax / (1 + (toFailure - 1) / k);

/// Treningi co 3–4 dni na zmianę po 5 i 10 powtórzeń z RIR 1, z 1RM
/// rosnącym o [weeklyGain] tygodniowo.
List<StrengthSample> _block({
  int sessions = 12,
  double oneRepMax = 120,
  double weeklyGain = 0,
}) => [
  for (var index = 0; index < sessions; index++)
    StrengthSample(
      date: _start.add(Duration(days: index * 7 ~/ 2)),
      loadKg: _loadFor(
        oneRepMax * (1 + weeklyGain * index / 2),
        index.isEven ? 6 : 11,
      ),
      reps: index.isEven ? 5 : 10,
      reportedReserve: 1,
    ),
];

const _model = ExperimentalModel(reserveCorrection: 0);

SetResult _attempt(int reps, double kg, {int? rir, bool toFailure = false}) =>
    SetResult(
      measure: Measure.reps,
      value: reps,
      weightKg: kg,
      reserve: rir,
      toFailure: toFailure,
    );

void main() {
  group('prognoza na dzień testu', () {
    test('przy stałej sile trafia w 1RM, a przedział go obejmuje', () {
      final samples = _block();
      final forecast = _model.forecast(
        samples,
        samples.last.date.add(const Duration(days: 14)),
      )!;

      expect(forecast.estimate.kilograms, closeTo(120, 4));
      expect(forecast.estimate.lowKg!, lessThan(120));
      expect(forecast.estimate.highKg!, greaterThan(120));
      expect(forecast.direction, TrendDirection.flat);
    });

    test('przedział rośnie z odległością do testu', () {
      final samples = _block();
      double width(int days) {
        final estimate = _model
            .forecast(samples, samples.last.date.add(Duration(days: days)))!
            .estimate;
        return estimate.highKg! - estimate.lowKg!;
      }

      expect(width(60), greaterThan(width(3)));
    });

    test('rosnąca siła daje kierunek „rośnie”', () {
      final samples = _block(weeklyGain: 0.03);
      final forecast = _model.forecast(samples, samples.last.date)!;

      expect(forecast.recentChange!, greaterThan(StrengthForecast.noise));
      expect(forecast.direction, TrendDirection.up);
      expect(forecast.direction!.label, 'rośnie');
    });

    test('za krótka historia nie ma kierunku', () {
      final samples = _block(sessions: 4);
      expect(_model.forecast(samples, samples.last.date)!.direction, isNull);
      expect(_model.forecast(const [], DateTime(2027)), isNull);
    });
  });

  group('wynik spodziewany w teście', () {
    final forecast = _model.forecast(
      _block(),
      _start.add(const Duration(days: 50)),
    )!;
    final m = forecast.estimate.kilograms;

    test('1RM i xRM w kilogramach', () {
      final oneRm = TestPrediction.of(
        TestedExercise(name: 'Squat', kind: TestKind.oneRepMax),
        forecast,
        usesBodyweight: false,
      )!;
      final fiveRm = TestPrediction.of(
        TestedExercise(name: 'Squat', kind: TestKind.repMax, reps: 5),
        forecast,
        usesBodyweight: false,
      )!;

      expect(oneRm.value, closeTo(m, 1e-6));
      expect(oneRm.low, lessThan(oneRm.value));
      expect(fiveRm.value, closeTo(forecast.state.loadToFailure(5), 1e-6));
      expect(fiveRm.value, lessThan(oneRm.value));
      expect(
        oneRm.valueText,
        matches(RegExp(r'^\d+(,5)? kg \(\d+(,5)?–\d+(,5)?\)$')),
      );
    });

    test('z masą ciała podaje obciążenie', () {
      final pullUp = TestPrediction.of(
        TestedExercise(name: 'Pull-up', kind: TestKind.oneRepMax),
        forecast,
        usesBodyweight: true,
        bodyKg: 80,
      )!;

      expect(pullUp.value, closeTo(m - 80, 1e-6));
      expect(pullUp.valueText, startsWith('masa ciała + '));
      expect(
        TestPrediction.of(
          TestedExercise(name: 'Pull-up', kind: TestKind.oneRepMax),
          forecast,
          usesBodyweight: true,
        ),
        isNull,
      );
    });

    test('maks. powtórzeń z masą ciała i AMRAP w powtórzeniach', () {
      final maxReps = TestPrediction.of(
        TestedExercise(name: 'Pull-up', kind: TestKind.maxReps),
        forecast,
        usesBodyweight: true,
        bodyKg: 80,
      )!;
      final amrap = TestPrediction.of(
        TestedExercise(
          name: 'Squat',
          kind: TestKind.amrap,
          load: const TestLoad.percent(75),
        ),
        forecast,
        usesBodyweight: false,
      )!;

      expect(maxReps.isReps, isTrue);
      expect(maxReps.value, closeTo(forecast.state.repsToFailureAt(80), 1e-6));
      expect(amrap.value, closeTo(1 + forecast.state.k / 3, 1e-6));
      expect(amrap.loadKg, closeTo(m * 0.75, 1e-6));
      expect(amrap.valueText, matches(RegExp(r'^\d+ powt\. \(\d+–\d+\)$')));
      expect(amrap.repRange.min, lessThanOrEqualTo(amrap.repRange.max));
      expect(
        TestPrediction.of(
          TestedExercise(name: 'Squat', kind: TestKind.maxReps),
          forecast,
          usesBodyweight: false,
        ),
        isNull,
      );
    });
  });

  group('podejścia', () {
    const curve = StrengthState(oneRepMaxKg: 120, k: 36);

    test('plan to ok. 91%, 96% i 100% prognozy', () {
      expect(
        [
          for (var index = 0; index < 3; index++)
            Attempts.planned(index, 120, stepKg: 2.5),
        ],
        [110, 115, 120],
      );
    });

    test('udane podejście z zapasem przesuwa cel w połowie drogi', () {
      final target = Attempts.updatedTarget(
        120,
        loadKg: 110,
        result: _attempt(1, 110, rir: 2),
        reps: 1,
        curve: curve,
      );
      // 110 × (1 + 2/36) ≈ 116,1, a w połowie drogi do 120: ok. 118.
      expect(target, closeTo((120 + 110 * (1 + 2 / 36)) / 2, 1e-9));
    });

    test('udane podejście bez RIR nie obniża celu', () {
      double after(double loadKg, {int? rir, bool toFailure = false}) =>
          Attempts.updatedTarget(
            100,
            loadKg: loadKg,
            result: _attempt(1, loadKg, rir: rir, toFailure: toFailure),
            reps: 1,
            curve: curve,
          );
      expect(after(90), 100);
      // Podniesione więcej, niż mówiła prognoza.
      expect(after(102.5), 102.5);
      expect(after(90, rir: 0), 90);
      expect(after(90, toFailure: true), 90);
    });

    test('bez RIR podejścia idą według planu 91%, 96%, 100%', () {
      final exercise = StrengthExercise(
        name: 'OHP',
        reps: IntRange.exactly(1),
        sets: 3,
        tracksWeight: true,
      );
      const corrector = AttemptCorrector(targetKg: 100, curve: curve);
      final today = [_attempt(1, 90)];
      final second = corrector.after(exercise, today, 1)!.weightKg!;
      expect(second, 95);
      today.add(_attempt(1, second));
      expect(corrector.after(exercise, today, 2)!.weightKg, 100);
    });

    test('następne podejście: rośnie, ale najwyżej o 10%', () {
      final next = Attempts.next(
        1,
        118,
        previousKg: 110,
        result: _attempt(1, 110, rir: 2),
        reps: 1,
        stepKg: 2.5,
      );
      expect(next, 112.5);
      final capped = Attempts.next(
        1,
        200,
        previousKg: 100,
        result: _attempt(1, 100, rir: 4),
        reps: 1,
        stepKg: 2.5,
      );
      expect(capped, 110);
    });

    test('po nieudanym ten sam ciężar, po maksimum koniec', () {
      expect(
        Attempts.next(
          2,
          120,
          previousKg: 117.5,
          result: _attempt(0, 117.5),
          reps: 1,
          stepKg: 2.5,
        ),
        117.5,
      );
      expect(
        Attempts.next(
          1,
          120,
          previousKg: 117.5,
          result: _attempt(1, 117.5, rir: 0),
          reps: 1,
          stepKg: 2.5,
        ),
        isNull,
      );
      expect(
        Attempts.next(
          3,
          120,
          previousKg: 120,
          result: _attempt(1, 120, rir: 1),
          reps: 1,
          stepKg: 2.5,
        ),
        isNull,
      );
    });

    test('podpowiedź na ekranie treningu: obciążenie bez masy ciała', () {
      final pullUp = StrengthExercise(
        name: 'Pull-up',
        reps: IntRange.exactly(1),
        sets: 3,
        tracksWeight: true,
        usesBodyweight: true,
        weightStepKg: 1.25,
      );
      const corrector = AttemptCorrector(
        targetKg: 120,
        curve: curve,
        bodyWeightKg: 80,
      );

      final correction = corrector.after(pullUp, [_attempt(1, 30, rir: 2)], 1)!;

      expect(correction.reason, 'Podejście 1 udane, RIR 2');
      expect(correction.label, startsWith('Następne podejście: '));
      expect(correction.weightKg!, greaterThan(30));
      expect(corrector.after(pullUp, [_attempt(1, 30, rir: 0)], 1), isNull);
      expect(
        corrector.after(pullUp, [_attempt(0, 30)], 1)!.reason,
        'Podejście 1 nieudane: spróbuj jeszcze raz',
      );
    });
  });

  group('trening dnia testu', () {
    final squat = StrengthExercise(
      name: 'Back Squat',
      reps: IntRange(5, 5),
      sets: 3,
      tracksWeight: true,
      weightStepKg: 2.5,
    );
    final pullUp = StrengthExercise(
      name: 'Pull-up',
      reps: IntRange(5, 8),
      sets: 3,
      tracksWeight: true,
      usesBodyweight: true,
      weightStepKg: 1.25,
    );
    final warmUp = TimedExercise(
      name: 'Rower',
      duration: const Duration(minutes: 5),
    );
    final plan = TrainingPlan(
      id: 'plan',
      name: 'Siła',
      workouts: [
        Workout(name: 'A', warmUp: [warmUp], mainExercises: [squat, pullUp]),
      ],
    );
    final testDay = TestDay(
      date: DateTime(2027, 2, 15),
      exercises: [
        TestedExercise(name: 'Back Squat', kind: TestKind.repMax, reps: 3),
        TestedExercise(name: 'Pull-up', kind: TestKind.maxReps),
        TestedExercise(name: 'Bench Press', kind: TestKind.oneRepMax),
      ],
    );

    test('podejścia, seria do upadku i rozgrzewka z planu', () {
      final workout = TestWorkout.build(testDay, plan)!;

      expect(workout.name, 'Test · Siła');
      expect(workout.exercisesIn(WorkoutPhase.warmUp).single.name, 'Rower');
      final main = workout
          .exercisesIn(WorkoutPhase.main)
          .cast<StrengthExercise>();
      expect(main.map((exercise) => exercise.name), ['Back Squat', 'Pull-up']);
      final attempts = main.first;
      expect(attempts.sets, 3);
      expect(attempts.reps, IntRange.exactly(3));
      expect(attempts.rampUp, isNotNull);
      expect(attempts.reserveText, '2-1-0');
      final toFailure = main.last;
      expect(toFailure.sets, 1);
      expect(toFailure.isAmrapSet(0), isTrue);
      expect(toFailure.usesBodyweight, isTrue);
    });

    test('bez ćwiczeń z planu nie ma treningu testu', () {
      final other = TestDay(
        date: DateTime(2027, 2, 15),
        exercises: [TestedExercise(name: 'Deadlift', kind: TestKind.oneRepMax)],
      );
      expect(TestWorkout.build(other, plan), isNull);
    });
  });
}
