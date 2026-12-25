import 'dart:math' as math;

import 'comeback.dart';
import 'completed_workout.dart';
import 'exercise.dart';
import 'progress.dart';
import 'set_result.dart';
import 'strength_model.dart';
import 'workout_variant.dart';

/// Asystent ciężaru na kolejny trening: podwójna progresja albo ciężar
/// dobierany do RIR z szacunku 1RM wybranego modelu.
///
/// Ćwiczenia bez zakresu powtórzeń w serii (na czas, na dystans, techniką
/// specjalistyczną i na sumę powtórzeń) dostają skok, gdy poprzednio wszystko
/// wyszło w całości, a poza tym te same ulgi co pozostałe.
class ProgressionAdvisor {
  const ProgressionAdvisor(this.model);

  final OneRepMaxModel model;

  /// Podpowiedź dla [exercise] z dzisiejszego planu.
  ///
  /// [comparable] to wcześniejsze wykonania z tym samym celem serii, od
  /// najnowszego, [samples] historia ćwiczenia od najstarszego, a
  /// [bodyWeightKg] ostatnia znana masa ciała. [comeback] to powrót po
  /// przerwie, od której ćwiczenie nie miało jeszcze pełnego ciężaru:
  /// zmniejsza ciężary o ulgę na dziś, a progresja czeka do jej końca.
  /// [variant] mówi, że trwa lżejszy tydzień albo taper i [exercise] ma już
  /// mniej serii i wyższy RIR, a [latest] to ostatnie wykonanie ćwiczenia
  /// w dowolnym zapisie. `null`, gdy nie ma podstaw do podpowiedzi.
  WeightAdvice? adviseFor(
    Exercise exercise, {
    required List<ExerciseLog> comparable,
    required List<StrengthSample> samples,
    required DateTime today,
    double? bodyWeightKg,
    Comeback? comeback,
    WorkoutVariant? variant,
    ExerciseLog? latest,
  }) {
    if (!exercise.tracksWeight) return null;
    final body = exercise.usesBodyweight ? bodyWeightKg : 0.0;
    final strength = exercise is StrengthExercise ? exercise : null;
    final range = exercise.loadReps;
    final state = body == null || range == null
        ? null
        : model.stateAt(samples, today);
    final step = exercise.weightStepKg;
    // Ciężar dotyczy najcięższej serii, w piramidzie nie pierwszej.
    final reserve = exercise.reserveForSet(exercise.setsBeforeTop);
    final reduction = comeback?.reductionAt(today) ?? 0;
    final reliefText = reduction > 0
        ? comeback!.describe(
            today,
            fewerSets:
                comeback.hasFewerSetsAt(today) &&
                (latest?.exercise?.sets ?? 0) > exercise.sets,
          )
        : null;

    /// Obciążenie z całkowitego ciężaru [total] po uldze, w dół do skoku,
    /// razem z ulgą do zapisania w historii.
    ({double kg, bool isBodyweightOnly, Relief? relief}) load(double total) {
      final full = _floorToStep(total - body!, step);
      final added = _floorToStep(total * (1 - reduction) - body, step);
      return (
        kg: math.max(0, added),
        isBodyweightOnly: exercise.usesBodyweight && added <= 0,
        relief: reduction > 0
            ? Relief(reduction: reduction, fullWeightKg: math.max(0, full))
            : null,
      );
    }

    if (variant != null) {
      if (!variant.isReduced) return null;
      final last = samples.lastOrNull;
      if (last != null && state != null && body != null && range != null) {
        final reps =
            strength?.effectiveProgression == ProgressionMode.loadToReserve
            ? range.max
            : last.reps.clamp(range.min, range.max);
        final suggestion = load(state.loadFor(reps, reserve ?? 0));
        return WeightAdvice.reduced(
          variant,
          suggestion.kg,
          reps: reps,
          reserve: reserve,
          isBodyweightOnly: suggestion.isBodyweightOnly,
          relief: suggestion.relief,
          reliefText: reliefText,
        );
      }
      // Bez szacunku 1RM najwyższy ciężar z ostatniego treningu.
      final heaviest = _heaviest(comparable.firstOrNull ?? latest);
      if (heaviest == null) return null;
      if (reduction == 0 || body == null) {
        return WeightAdvice.reduced(
          variant,
          heaviest,
          reps: null,
          reserve: reserve,
          isBodyweightOnly: exercise.usesBodyweight && heaviest <= 0,
        );
      }
      final lighter = load(heaviest + body);
      return WeightAdvice.reduced(
        variant,
        lighter.kg,
        reps: null,
        reserve: reserve,
        isBodyweightOnly: lighter.isBodyweightOnly,
        relief: lighter.relief,
        reliefText: reliefText,
      );
    }

    if (strength != null &&
        strength.effectiveProgression == ProgressionMode.loadToReserve &&
        state != null &&
        reserve != null) {
      final suggestion = load(state.loadFor(strength.reps.max, reserve));
      return WeightAdvice.load(
        suggestion.kg,
        reps: strength.reps.max,
        reserve: reserve,
        isBodyweightOnly: suggestion.isBodyweightOnly,
        relief: suggestion.relief,
        reliefText: reliefText,
      );
    }

    if (comparable.isEmpty) return null;
    final last = comparable.first;
    if (comeback != null) {
      if (reduction == 0) return WeightAdvice.fullAgain();
      return WeightAdvice.comeback(
        relief: Relief(
          reduction: reduction,
          fullWeightKg: _heaviest(last) ?? 0,
        ),
        reliefText: reliefText!,
        stepKg: step,
        bodyKg: exercise.usesBodyweight ? bodyWeightKg ?? 0 : 0,
      );
    }
    if (last.results.any((result) => result.weightKg == null)) return null;
    if (strength == null) {
      if (last.isFullyDone) return WeightAdvice.increase(step, exercise);
      return switch (last.exercise?.holdReason(last.results)) {
        final reason? => WeightAdvice.keep(reason),
        null => null,
      };
    }
    if (last.isFullyDone) {
      if (state != null) {
        final heaviest = last.results
            .map((result) => result.weightKg! + body!)
            .reduce(math.max);
        final needed = strength.reps.min + (reserve ?? 0);
        if (state.reportedRepsAt(heaviest + step) < needed) {
          return WeightAdvice.addReps(strength.reps.max, tooBigStepKg: step);
        }
        final top = strength.reps.max + (reserve ?? 0);
        if (state.reportedRepsAt(heaviest + 2 * step) >= top) {
          return WeightAdvice.increase(2 * step, exercise, isBig: true);
        }
      }
      return WeightAdvice.increase(step, exercise);
    }
    if (comparable.length >= 2 &&
        comparable.take(2).every((log) => _belowBottom(log, strength))) {
      return WeightAdvice.decrease(step);
    }
    return WeightAdvice.addReps(strength.reps.max);
  }

  /// Najwyższy ciężar w [log]; `null`, gdy serie były bez ciężaru.
  static double? _heaviest(ExerciseLog? log) {
    final weights = [
      for (final result in log?.results ?? const <SetResult>[])
        ?result.weightKg,
    ];
    return weights.isEmpty ? null : weights.reduce(math.max);
  }

  /// Wynik [exercise] z poprzedniego razu z podpowiedzią asystenta zamiast
  /// prostego skoku; `null`, gdy ćwiczenia nie ma w historii.
  ///
  /// Przerwę liczy się od ostatniego treningu w ogóle, ale ulga dotyczy
  /// tylko ćwiczeń, które od powrotu nie miały jeszcze pełnego ciężaru:
  /// nowe ćwiczenie nie ma czego odzyskiwać.
  PreviousPerformance? previousFor(
    TrainingHistory history,
    Exercise exercise, {
    required DateTime today,
    WorkoutVariant? variant,
  }) {
    final comeback = history.comebackAt(today);
    final previous = history.previousFor(exercise);
    if (previous == null || !exercise.tracksWeight) return previous;
    final summary = history.exerciseNamed(exercise.name);
    final lastFull = history.lastFullLoadOf(exercise.name);
    final isStillLighter =
        comeback != null &&
        lastFull != null &&
        lastFull.isBefore(comeback.since);
    return previous.withAdvice(
      adviseFor(
        exercise,
        comparable: history.comparableLogs(exercise),
        samples: summary == null
            ? const []
            : StrengthSample.fromSummary(summary),
        today: today,
        bodyWeightKg: history.latestBodyWeightKg,
        comeback: isStillLighter ? comeback : null,
        variant: variant,
        latest: previous.log,
      ),
    );
  }

  static double _floorToStep(double kg, double step) =>
      ((kg + 1e-9) / step).floorToDouble() * step;

  /// Któraś seria poniżej dolnej granicy przy RIR nie wyższym niż w planie
  /// na tamten dzień. Lżejsze serie po najcięższej się nie liczą.
  static bool _belowBottom(ExerciseLog log, StrengthExercise exercise) {
    final planned = log.exercise ?? exercise;
    for (final (index, result) in log.results.indexed) {
      final set = log.setNumber(index) - 1;
      if (!planned.leadsProgress(set)) continue;
      if (result.value >= exercise.reps.min) continue;
      final target = planned.reserveForSet(set);
      if (target == null || (result.reserve ?? 0) <= target) return true;
    }
    return false;
  }
}
