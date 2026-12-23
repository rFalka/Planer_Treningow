import 'dart:math' as math;

import 'exercise.dart';
import 'progress.dart';
import 'formatting.dart';
import 'int_range.dart';
import 'language.dart';
import 'ramp_up.dart';
import 'set_correction.dart';
import 'set_result.dart';
import 'strength_model.dart';
import 'strength_test.dart';
import 'workout.dart';
import 'training_plan.dart';

/// Wynik spodziewany w teście: ciężar albo powtórzenia z przedziałem 80%.
class TestPrediction {
  const TestPrediction({
    required this.test,
    required this.value,
    required this.low,
    required this.high,
    required this.isReps,
    required this.forecast,
    this.isBodyweight = false,
    this.loadKg,
  });

  /// Prognoza dla [test] z [forecast]. [bodyKg] to ostatnia masa ciała
  /// w ćwiczeniu z masą ciała; `null`, gdy test potrzebuje masy ciała,
  /// a jej nie ma.
  static TestPrediction? of(
    TestedExercise test,
    StrengthForecast forecast, {
    required bool usesBodyweight,
    double? bodyKg,
  }) {
    final body = usesBodyweight ? bodyKg : 0.0;
    if (body == null) return null;
    final estimate = forecast.estimate;
    final middle = forecast.state;
    final states = [
      middle.withOneRepMax(estimate.lowKg ?? estimate.kilograms),
      middle,
      middle.withOneRepMax(estimate.highKg ?? estimate.kilograms),
    ];
    switch (test.kind) {
      case TestKind.oneRepMax || TestKind.repMax:
        final loads = [
          for (final state in states) state.loadToFailure(test.reps) - body,
        ];
        return TestPrediction(
          test: test,
          value: loads[1],
          low: loads[0],
          high: loads[2],
          isReps: false,
          forecast: forecast,
          isBodyweight: usesBodyweight,
        );
      case TestKind.maxReps:
        if (!usesBodyweight) return null;
        return _reps(test, forecast, states, body, isBodyweight: true);
      case TestKind.amrap:
        final load = test.load!.totalKg(
          oneRepMaxKg: middle.oneRepMaxKg,
          bodyKg: body,
        );
        return _reps(
          test,
          forecast,
          states,
          load,
          isBodyweight: usesBodyweight,
          addedKg: load - body,
        );
    }
  }

  static TestPrediction _reps(
    TestedExercise test,
    StrengthForecast forecast,
    List<StrengthState> states,
    double loadKg, {
    required bool isBodyweight,
    double? addedKg,
  }) {
    final reps = [
      for (final state in states) math.max(0.0, state.repsToFailureAt(loadKg)),
    ];
    return TestPrediction(
      test: test,
      value: reps[1],
      low: reps[0],
      high: reps[2],
      isReps: true,
      forecast: forecast,
      isBodyweight: isBodyweight,
      loadKg: addedKg,
    );
  }

  final TestedExercise test;

  /// Ciężar (w ćwiczeniu z masą ciała samo obciążenie) albo powtórzenia.
  final double value;
  final double low;
  final double high;
  final bool isReps;
  final bool isBodyweight;

  /// Obciążenie w teście AMRAP (w ćwiczeniu z masą ciała ponad masę ciała).
  final double? loadKg;
  final StrengthForecast forecast;

  /// Kierunek zmian szacunku w ostatnich tygodniach.
  TrendDirection? get direction => forecast.direction;

  /// Np. „121 kg (114–128)”, „+22,5 kg (18–27)” albo „11 powt. (9–13)”.
  String get valueText {
    if (isReps) {
      return tr(
        '${value.round()} powt. '
            '(${low.floor()}–${high.ceil()})',
        '${formatReps(value.round())} '
            '(${low.floor()}–${high.ceil()})',
      );
    }
    final prefix = isBodyweight ? tr('masa ciała + ', 'body weight + ') : '';
    return '$prefix${formatEstimatedWeight(value)} kg '
        '(${formatEstimatedWeight(low)}–${formatEstimatedWeight(high)})';
  }

  /// Zakres powtórzeń do pokazania w treningu testu, np. 9–13.
  ({int min, int max}) get repRange {
    final min = math.max(1, low.floor());
    return (min: min, max: math.max(min, high.ceil()));
  }
}

/// Podejścia w teście 1RM albo xRM.
///
/// Plan to ok. 91%, 96% i 100% prognozy, jak u trójboistów na zawodach
/// (otwarcie ok. 91–92% wyniku dnia: Howells 2022, Travis 2020). Po każdym
/// udanym podejściu cel przesuwa się w połowie drogi do tego, co wynika
/// z podejścia i wpisanego RIR (bez RIR zostaje bez zmian); po nieudanym następne podejście jest na tym
/// samym ciężarze.
abstract final class Attempts {
  static const fractions = [0.91, 0.96, 1.0];

  /// Najwyżej tyle w górę między podejściami.
  static const maxJump = 0.10;

  /// Ciężar podejścia [index] (całkowity) przy celu [targetKg],
  /// zaokrąglony do [stepKg].
  static double planned(int index, double targetKg, {required double stepKg}) =>
      _round(
        fractions[index.clamp(0, fractions.length - 1)] * targetKg,
        stepKg,
      );

  /// Cel po podejściu [loadKg] (całkowity) z [result], przy krzywej
  /// [curve] i [reps] wymaganych powtórzeniach.
  static double updatedTarget(
    double targetKg, {
    required double loadKg,
    required SetResult result,
    required int reps,
    required StrengthState curve,
  }) {
    if (result.value < reps) return math.min(targetKg, loadKg);
    final reserve = result.toFailure ? 0 : result.reserve;
    // Udane podejście bez wpisanego RIR nie mówi, ile zostało zapasu, więc
    // plan się nie zmienia.
    if (reserve == null) return math.max(targetKg, loadKg);
    if (reserve == 0) return loadKg;
    final fromAttempt = StrengthState.fromSet(
      loadKg,
      result.value,
      reserve: reserve,
      curve: curve,
    ).loadToFailure(reps);
    return (targetKg + fromAttempt) / 2;
  }

  /// Ciężar następnego podejścia po [previousKg] z [result]; `null`, gdy
  /// test się skończył (podejście do upadku albo ostatnie podejście).
  static double? next(
    int nextIndex,
    double targetKg, {
    required double previousKg,
    required SetResult result,
    required int reps,
    required double stepKg,
  }) {
    if (nextIndex >= fractions.length) return null;
    final failed = result.value < reps;
    if (failed) return previousKg;
    if (result.toFailure || result.reserve == 0) return null;
    final planned = _round(fractions[nextIndex] * targetKg, stepKg);
    final atLeast = previousKg + stepKg;
    final atMost = _floor(previousKg * (1 + maxJump), stepKg);
    return math.min(math.max(planned, atLeast), math.max(atLeast, atMost));
  }

  static double _round(double kg, double step) =>
      (kg / step).roundToDouble() * step;

  static double _floor(double kg, double step) =>
      ((kg + 1e-9) / step).floorToDouble() * step;
}

/// Trening dnia testu z jednego ćwiczenia planu.
abstract final class TestExercises {
  static const rest = Duration(minutes: 4);

  /// Rozgrzewka przed pierwszym podejściem, liczona od jego ciężaru.
  static const warmUp = '5 @ 55%, 3 @ 75%, 1 @ 90%';

  /// Rozgrzewka przed serią AMRAP, liczona od jej ciężaru.
  static const amrapWarmUp = '5 @ 50%, 3 @ 75%';

  /// Ćwiczenie do treningu testu na bazie [base] z planu.
  static StrengthExercise build(
    TestedExercise test,
    StrengthExercise base, {
    TestPrediction? prediction,
  }) {
    final notes = [
      if (test.hasAttempts)
        tr(
          'Trzy podejścia: ok. 91%, 96% i 100% prognozy, przerwa 3–5 min. '
              'Po każdym wpisz RIR; nieudane podejście to 0 powtórzeń.',
          'Three attempts: about 91%, 96% and 100% of the forecast, '
              '3–5 min rest. Enter RIR after each one; a failed attempt '
              'is 0 reps.',
        )
      else
        tr(
          'Jedna seria do upadku${test.kind == TestKind.amrap ? ' na ${test.load!.label}' : ''}.',
          'One set to '
              'failure${test.kind == TestKind.amrap ? ' with ${test.load!.label}' : ''}.',
        ),
      if (prediction != null)
        tr(
          'Prognoza: ${prediction.valueText}.',
          'Forecast: ${prediction.valueText}.',
        ),
    ];
    if (test.hasAttempts) {
      return StrengthExercise(
        name: base.name,
        reps: IntRange.exactly(test.reps),
        sets: Attempts.fractions.length,
        rest: rest,
        tracksWeight: true,
        usesBodyweight: base.usesBodyweight,
        weightStepKg: base.weightStepKg,
        reserveTargets: const [2, 1, 0],
        rampUp: base.rampUp ?? RampUp.parse(warmUp),
        notes: notes,
      );
    }
    final range = prediction?.repRange ?? (min: 1, max: 1);
    return StrengthExercise(
      name: base.name,
      reps: IntRange(range.min, range.max),
      tracksWeight: base.tracksWeight || test.kind == TestKind.amrap,
      usesBodyweight: base.usesBodyweight,
      weightStepKg: base.weightStepKg,
      reserveTargets: const [0],
      amrapSets: const {0},
      rampUp: test.kind == TestKind.amrap ? RampUp.parse(amrapWarmUp) : null,
      notes: notes,
    );
  }
}

/// Trening dnia testu: rozgrzewka z planu i ćwiczenia testu po kolei.
abstract final class TestWorkout {
  /// Trening testu [test] z ćwiczeń [plan]; ćwiczenia, których nie ma
  /// w planie, się pomija. `null`, gdy nie zostało żadne.
  static Workout? build(
    TestDay test,
    TrainingPlan plan, {
    Map<String, TestPrediction> predictions = const {},
  }) {
    final main = <Exercise>[];
    for (final tested in test.exercises) {
      final base = plan.strengthExerciseNamed(tested.name);
      if (base == null) continue;
      main.add(
        TestExercises.build(tested, base, prediction: predictions[tested.name]),
      );
    }
    if (main.isEmpty) return null;
    return Workout(
      name: 'Test · ${plan.name}',
      warmUp: _warmUpFor(plan, main.first.name),
      mainExercises: main,
    );
  }

  /// Rozgrzewka pierwszego treningu planu z ćwiczeniem [name].
  static List<Exercise> _warmUpFor(TrainingPlan plan, String name) {
    final key = exerciseKey(name);
    for (final workout in plan.workouts) {
      final hasIt = workout
          .exercisesIn(WorkoutPhase.main)
          .any((exercise) => exerciseKey(exercise.name) == key);
      if (hasIt) return workout.exercisesIn(WorkoutPhase.warmUp);
    }
    return const [];
  }
}

/// Podpowiedź następnego podejścia w teście 1RM albo xRM.
class AttemptCorrector {
  const AttemptCorrector({
    required this.targetKg,
    required this.curve,
    this.bodyWeightKg,
  });

  /// Prognoza wyniku (całkowity ciężar) przed pierwszym podejściem.
  final double targetKg;

  /// Krzywa powtórzeń z historii ćwiczenia.
  final StrengthState curve;

  /// Masa ciała w ćwiczeniu z masą ciała.
  final double? bodyWeightKg;

  /// Propozycja na podejście [nextIndex] po wynikach [today]; `null`,
  /// gdy test się skończył albo nie ma podstaw.
  SetCorrection? after(
    StrengthExercise exercise,
    List<SetResult> today,
    int nextIndex,
  ) {
    if (nextIndex < 1 || today.length < nextIndex) return null;
    final body = exercise.usesBodyweight ? bodyWeightKg ?? 0 : 0.0;
    final reps = exercise.reps.min;
    var target = targetKg;
    for (final result in today.take(nextIndex)) {
      final load = (result.weightKg ?? 0) + body;
      if (load <= 0) return null;
      target = Attempts.updatedTarget(
        target,
        loadKg: load,
        result: result,
        reps: reps,
        curve: curve,
      );
    }
    final last = today[nextIndex - 1];
    final previous = (last.weightKg ?? 0) + body;
    final next = Attempts.next(
      nextIndex,
      target,
      previousKg: previous,
      result: last,
      reps: reps,
      stepKg: exercise.weightStepKg,
    );
    if (next == null || nextIndex >= exercise.sets) return null;
    final failed = last.value < reps;
    final reason = failed
        ? tr(
            'Podejście $nextIndex nieudane: spróbuj jeszcze raz',
            'Attempt $nextIndex failed: try again',
          )
        : tr(
            'Podejście $nextIndex udane, RIR ${last.reserve ?? '?'}',
            'Attempt $nextIndex done, RIR ${last.reserve ?? '?'}',
          );
    return SetCorrection(
      reason: reason,
      weightKg: math.max(0, next - body),
      next: tr('Następne podejście', 'Next attempt'),
    );
  }
}

/// Prognozy wyników testu z historii treningów.
abstract final class TestReadiness {
  /// Prognoza dla każdego ćwiczenia [test], które jest w [plan] i ma
  /// historię; kluczem jest nazwa z testu.
  static Map<String, TestPrediction> predict(
    TestDay test,
    TrainingPlan plan,
    TrainingHistory history,
    ExperimentalModel model,
  ) => {
    for (final tested in test.exercises)
      tested.name: ?predictOne(test, tested, plan, history, model),
  };

  /// Prognoza dla jednego ćwiczenia [tested]; `null` bez historii albo bez
  /// ćwiczenia w planie.
  static TestPrediction? predictOne(
    TestDay test,
    TestedExercise tested,
    TrainingPlan plan,
    TrainingHistory history,
    ExperimentalModel model,
  ) {
    final base = plan.strengthExerciseNamed(tested.name);
    final summary = history.exerciseNamed(tested.name);
    if (base == null || summary == null) return null;
    final forecast = model.forecast(
      StrengthSample.fromSummary(summary),
      test.date,
    );
    if (forecast == null) return null;
    return TestPrediction.of(
      tested,
      forecast,
      usesBodyweight: base.usesBodyweight,
      bodyKg: history.latestBodyWeightKg,
    );
  }
}

/// Najbliższy test ćwiczenia z prognozą wyniku.
class TestOutlook {
  const TestOutlook({
    required this.test,
    required this.tested,
    this.prediction,
  });

  /// Najbliższy test ćwiczenia o nazwie [name] we wszystkich [plans];
  /// `null`, gdy żaden przyszły test go nie obejmuje.
  static TestOutlook? find(
    String name,
    Iterable<TrainingPlan> plans,
    TrainingHistory history,
    ExperimentalModel model,
    DateTime now,
  ) {
    TestOutlook? best;
    for (final plan in plans) {
      for (final test in plan.tests) {
        if (test.daysUntil(now) < 0) continue;
        final tested = test.exerciseNamed(name);
        if (tested == null) continue;
        if (best != null && !test.date.isBefore(best.test.date)) continue;
        best = TestOutlook(
          test: test,
          tested: tested,
          prediction: TestReadiness.predictOne(
            test,
            tested,
            plan,
            history,
            model,
          ),
        );
      }
    }
    return best;
  }

  final TestDay test;
  final TestedExercise tested;

  /// Prognoza; `null`, gdy historia jest za krótka.
  final TestPrediction? prediction;
}
