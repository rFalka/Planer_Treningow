import 'dart:math' as math;

import 'completed_workout.dart';
import 'exercise.dart';
import 'progress.dart';
import 'set_result.dart';
import 'strength_model.dart';
import 'training_break.dart';
import 'workout_variant.dart';

/// Asystent ciężaru na kolejny trening: podwójna progresja albo ciężar
/// dobierany do RIR z szacunku 1RM wybranego modelu.
class ProgressionAdvisor {
  const ProgressionAdvisor(this.model);

  final OneRepMaxModel model;

  /// Podpowiedź dla [exercise] z dzisiejszego planu.
  ///
  /// [comparable] to wcześniejsze wykonania o tym samym zapisie serii, od
  /// najnowszego, [samples] historia ćwiczenia od najstarszego, a
  /// [bodyWeightKg] ostatnia znana masa ciała. [pause] to przerwa przed
  /// dzisiejszym treningiem, a [variant] mówi, że trwa lżejszy tydzień albo
  /// taper
  /// i [exercise] ma już mniej serii i wyższy RIR, a [latest] to ostatnie
  /// wykonanie ćwiczenia w dowolnym zapisie. `null`, gdy nie ma podstaw do
  /// podpowiedzi.
  WeightAdvice? adviseFor(
    StrengthExercise exercise, {
    required List<ExerciseLog> comparable,
    required List<StrengthSample> samples,
    required DateTime today,
    double? bodyWeightKg,
    TrainingBreak? pause,
    WorkoutVariant? variant,
    ExerciseLog? latest,
  }) {
    if (!exercise.tracksWeight) return null;
    final body = exercise.usesBodyweight ? bodyWeightKg : 0.0;
    final state = body == null ? null : model.stateAt(samples, today);
    final step = exercise.weightStepKg;
    final reserve = exercise.reserveForSet(0);

    if (variant != null) {
      if (!variant.isReduced) return null;
      return _reduced(
        variant,
        exercise,
        samples,
        state,
        body,
        comparable.firstOrNull ?? latest,
      );
    }

    if (exercise.effectiveProgression == ProgressionMode.loadToReserve &&
        state != null &&
        reserve != null) {
      final total =
          state.loadFor(exercise.reps.max, reserve) *
          (1 - (pause?.reduction ?? 0));
      final added = _floorToStep(total - body!, step);
      return WeightAdvice.load(
        math.max(0, added),
        reps: exercise.reps.max,
        reserve: reserve,
        isBodyweightOnly: exercise.usesBodyweight && added <= 0,
        pause: pause,
      );
    }

    if (comparable.isEmpty) return null;
    if (pause != null) {
      return WeightAdvice.comeback(
        pause,
        stepKg: step,
        bodyKg: exercise.usesBodyweight ? bodyWeightKg ?? 0 : 0,
      );
    }
    final last = comparable.first;
    if (last.results.any((result) => result.weightKg == null)) return null;
    if (_allAtTop(last, exercise)) {
      if (state != null) {
        final heaviest = last.results
            .map((result) => result.weightKg! + body!)
            .reduce(math.max);
        final needed = exercise.reps.min + (reserve ?? 0);
        if (state.reportedRepsAt(heaviest + step) < needed) {
          return WeightAdvice.addReps(exercise.reps.max, tooBigStepKg: step);
        }
        final top = exercise.reps.max + (reserve ?? 0);
        if (state.reportedRepsAt(heaviest + 2 * step) >= top) {
          return WeightAdvice.increase(2 * step, isBig: true);
        }
      }
      return WeightAdvice.increase(step);
    }
    if (comparable.length >= 2 &&
        comparable.take(2).every((log) => _belowBottom(log, exercise))) {
      return WeightAdvice.decrease(step);
    }
    return WeightAdvice.addReps(exercise.reps.max);
  }

  /// Lżejszy tydzień albo taper: ciężar z szacunku 1RM na RIR z [exercise]
  /// (w lżejszym tygodniu wyższy, w taperze taki jak w planie), a bez
  /// szacunku najwyższy ciężar z ostatniego treningu [latest]. Powtórzenia
  /// jak ostatnio, w granicach zakresu.
  WeightAdvice? _reduced(
    WorkoutVariant variant,
    StrengthExercise exercise,
    List<StrengthSample> samples,
    StrengthState? state,
    double? body,
    ExerciseLog? latest,
  ) {
    final reserve = exercise.reserveForSet(0);
    final last = samples.lastOrNull;
    if (last != null && state != null && body != null) {
      final reps =
          exercise.effectiveProgression == ProgressionMode.loadToReserve
          ? exercise.reps.max
          : last.reps.clamp(exercise.reps.min, exercise.reps.max);
      final added = _floorToStep(
        state.loadFor(reps, reserve ?? 0) - body,
        exercise.weightStepKg,
      );
      return WeightAdvice.reduced(
        variant,
        math.max(0, added),
        reps: reps,
        reserve: reserve,
        isBodyweightOnly: exercise.usesBodyweight && added <= 0,
      );
    }
    final weights = [
      for (final result in latest?.results ?? const <SetResult>[])
        ?result.weightKg,
    ];
    if (weights.isEmpty) return null;
    final heaviest = weights.reduce(math.max);
    return WeightAdvice.reduced(
      variant,
      heaviest,
      reps: null,
      reserve: reserve,
      isBodyweightOnly: exercise.usesBodyweight && heaviest <= 0,
    );
  }

  /// Wynik [exercise] z poprzedniego razu z podpowiedzią asystenta zamiast
  /// prostego skoku; `null`, gdy ćwiczenia nie ma w historii. Przerwę
  /// liczy się od ostatniego treningu w [history].
  PreviousPerformance? previousFor(
    TrainingHistory history,
    Exercise exercise, {
    required DateTime today,
    WorkoutVariant? variant,
  }) {
    final previous = history.previousFor(exercise);
    if (previous == null ||
        exercise is! StrengthExercise ||
        !exercise.tracksWeight) {
      return previous;
    }
    final summary = history.exerciseNamed(exercise.name);
    return previous.withAdvice(
      adviseFor(
        exercise,
        comparable: history.comparableLogs(exercise),
        samples: summary == null
            ? const []
            : StrengthSample.fromSummary(summary),
        today: today,
        bodyWeightKg: history.latestBodyWeightKg,
        pause: TrainingBreak.between(history.lastWorkoutAt, today),
        variant: variant,
        latest: previous.log,
      ),
    );
  }

  static double _floorToStep(double kg, double step) =>
      ((kg + 1e-9) / step).floorToDouble() * step;

  /// Wszystkie serie zrobione, na górnej granicy i z RIR nie niższym niż
  /// w planie.
  static bool _allAtTop(ExerciseLog log, StrengthExercise exercise) {
    final expected = exercise.sets * (exercise.perSide ? 2 : 1);
    if (log.results.length < expected) return false;
    for (final (index, result) in log.results.indexed) {
      if (result.value < exercise.reps.max) return false;
      final target = exercise.reserveForSet(log.setNumber(index) - 1);
      if (target != null && (result.reserve ?? -1) < target) return false;
    }
    return true;
  }

  /// Któraś seria poniżej dolnej granicy przy RIR nie wyższym niż w planie.
  static bool _belowBottom(ExerciseLog log, StrengthExercise exercise) {
    for (final (index, result) in log.results.indexed) {
      if (result.value >= exercise.reps.min) continue;
      final target = exercise.reserveForSet(log.setNumber(index) - 1);
      if (target == null || (result.reserve ?? 0) <= target) return true;
    }
    return false;
  }
}
