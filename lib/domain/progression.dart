import 'dart:math' as math;

import 'completed_workout.dart';
import 'exercise.dart';
import 'progress.dart';
import 'strength_model.dart';

/// Asystent ciężaru na kolejny trening: podwójna progresja albo ciężar
/// dobierany do RIR z szacunku 1RM wybranego modelu.
class ProgressionAdvisor {
  const ProgressionAdvisor(this.model);

  final OneRepMaxModel model;

  /// Podpowiedź dla [exercise] z dzisiejszego planu.
  ///
  /// [comparable] to wcześniejsze wykonania o tym samym zapisie serii, od
  /// najnowszego, [samples] historia ćwiczenia od najstarszego, a
  /// [bodyWeightKg] ostatnia znana masa ciała. `null`, gdy nie ma podstaw
  /// do podpowiedzi.
  WeightAdvice? adviseFor(
    StrengthExercise exercise, {
    required List<ExerciseLog> comparable,
    required List<StrengthSample> samples,
    required DateTime today,
    double? bodyWeightKg,
  }) {
    if (!exercise.tracksWeight) return null;
    final body = exercise.usesBodyweight ? bodyWeightKg : 0.0;
    final state = body == null ? null : model.stateAt(samples, today);
    final step = exercise.weightStepKg;
    final reserve = exercise.reserveForSet(0);

    if (exercise.effectiveProgression == ProgressionMode.loadToReserve &&
        state != null &&
        reserve != null) {
      final total = state.loadFor(exercise.reps.max, reserve);
      final added = _floorToStep(total - body!, step);
      return WeightAdvice.load(
        math.max(0, added),
        reps: exercise.reps.max,
        reserve: reserve,
        isBodyweightOnly: exercise.usesBodyweight && added <= 0,
      );
    }

    if (comparable.isEmpty) return null;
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

  /// Wynik [exercise] z poprzedniego razu z podpowiedzią asystenta zamiast
  /// prostego skoku; `null`, gdy ćwiczenia nie ma w historii.
  PreviousPerformance? previousFor(
    TrainingHistory history,
    Exercise exercise, {
    required DateTime today,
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
