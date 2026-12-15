import 'errors.dart';
import 'exercise.dart';

enum WorkoutPhase {
  warmUp('Rozgrzewka'),
  main('Część główna');

  const WorkoutPhase(this.label);

  final String label;
}

/// Jeden krok treningu: ćwiczenie razem z częścią, do której należy.
class WorkoutStep {
  const WorkoutStep(this.phase, this.exercise);

  final WorkoutPhase phase;
  final Exercise exercise;

  /// W rozgrzewce nie zapisuje się wyników.
  bool get recordsResults => phase == WorkoutPhase.main;
}

/// Jednostka treningowa złożona z rozgrzewki i ćwiczeń głównych.
class Workout {
  Workout({
    required this.name,
    required List<Exercise> mainExercises,
    List<Exercise> warmUp = const [],
    this.description,
  }) : steps = List.unmodifiable([
         for (final exercise in warmUp)
           WorkoutStep(WorkoutPhase.warmUp, exercise),
         for (final exercise in mainExercises)
           WorkoutStep(WorkoutPhase.main, exercise),
       ]) {
    if (name.trim().isEmpty) {
      throw const ValidationException('Trening musi mieć nazwę.');
    }
    if (mainExercises.isEmpty) {
      throw ValidationException(
        '$name: potrzebne jest co najmniej 1 ćwiczenie główne.',
      );
    }
  }

  final String name;
  final String? description;

  /// Wszystkie ćwiczenia w kolejności wykonywania, od rozgrzewki.
  final List<WorkoutStep> steps;

  Iterable<Exercise> exercisesIn(WorkoutPhase phase) =>
      steps.where((step) => step.phase == phase).map((step) => step.exercise);

  /// Liczba serii roboczych, czyli tych z zapisem wyniku.
  int get workingSets =>
      exercisesIn(WorkoutPhase.main)
          .fold(0, (sum, exercise) => sum + exercise.sets);
}

/// Plan treningowy, czyli zestaw jednostek dla jednej osoby lub celu.
class TrainingPlan {
  TrainingPlan({
    required this.name,
    required List<Workout> workouts,
    this.description,
  }) : workouts = List.unmodifiable(workouts) {
    if (name.trim().isEmpty) {
      throw const ValidationException('Plan musi mieć nazwę.');
    }
    if (workouts.isEmpty) {
      throw ValidationException('$name: plan nie ma żadnego treningu.');
    }
  }

  final String name;
  final String? description;
  final List<Workout> workouts;
}
