import 'errors.dart';
import 'exercise.dart';
import 'exercise_blocks.dart';
import 'strength_test.dart';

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
///
/// Trening w budowie może nie mieć jeszcze ćwiczeń. Da się go zapisać, ale
/// nie rozpocząć: patrz [canStart].
class Workout {
  Workout({
    required this.name,
    this.description = '',
    List<Exercise> warmUp = const [],
    List<Exercise> mainExercises = const [],
  }) : steps = List.unmodifiable([
         for (final exercise in warmUp)
           WorkoutStep(WorkoutPhase.warmUp, exercise),
         for (final exercise in mainExercises.withSupersetsOrdered())
           WorkoutStep(WorkoutPhase.main, exercise),
       ]) {
    if (name.trim().isEmpty) {
      throw const ValidationException('Trening musi mieć nazwę.');
    }
  }

  final String name;
  final String description;

  /// Wszystkie ćwiczenia w kolejności wykonywania, od rozgrzewki.
  final List<WorkoutStep> steps;

  List<Exercise> exercisesIn(WorkoutPhase phase) => [
    for (final step in steps)
      if (step.phase == phase) step.exercise,
  ];

  /// Numery kroków należących do tego samego bloku co krok [stepIndex].
  BlockRange blockAt(int stepIndex) {
    final phase = steps[stepIndex].phase;
    final offset = steps.indexWhere((step) => step.phase == phase);
    final block = exercisesIn(phase).blockAt(stepIndex - offset);
    return (start: block.start + offset, end: block.end + offset);
  }

  /// Liczba serii roboczych, czyli tych z zapisem wyniku.
  int get workingSets =>
      exercisesIn(WorkoutPhase.main)
          .fold(0, (sum, exercise) => sum + exercise.sets);

  /// Bez ćwiczeń głównych nie byłoby czego zapisać w historii.
  bool get canStart => steps.any((step) => step.recordsResults);

  /// Czy w części głównej jest ćwiczenie z masą ciała. Wtedy trening zaczyna
  /// się od wpisania masy ciała.
  bool get usesBodyweight =>
      steps.any((step) => step.recordsResults && step.exercise.usesBodyweight);

  Workout copyWith({String? name, String? description}) => Workout(
    name: name ?? this.name,
    description: description ?? this.description,
    warmUp: exercisesIn(WorkoutPhase.warmUp),
    mainExercises: exercisesIn(WorkoutPhase.main),
  );

  /// Ten sam trening z inną listą ćwiczeń w jednej części.
  Workout withExercises(WorkoutPhase phase, List<Exercise> exercises) =>
      Workout(
        name: name,
        description: description,
        warmUp: phase == WorkoutPhase.warmUp
            ? exercises
            : exercisesIn(WorkoutPhase.warmUp),
        mainExercises: phase == WorkoutPhase.main
            ? exercises
            : exercisesIn(WorkoutPhase.main),
      );
}

/// Plan treningowy, czyli zestaw jednostek dla jednej osoby lub celu.
/// Skąd pochodzi plan udostępniony przez trenera.
class PlanSource {
  const PlanSource({
    required this.originId,
    required this.sharedAt,
    this.author = '',
  });

  /// Identyfikator planu u trenera. Po nim kolejna wersja zastępuje
  /// poprzednią.
  final String originId;

  /// Kiedy trener utworzył kod; nowszy kod to nowsza wersja planu.
  final DateTime sharedAt;

  /// Podpis trenera, np. „Jan Kubasiak”; pusty, gdy się nie podpisał.
  final String author;
}

class TrainingPlan {
  TrainingPlan({
    required this.id,
    required this.name,
    this.description = '',
    List<Workout> workouts = const [],
    this.source,
    this.assistantEnabled = true,
    List<TestDay> tests = const [],
  }) : workouts = List.unmodifiable(workouts),
       tests = List.unmodifiable(
         <TestDay>[...tests]
           ..sort((TestDay a, TestDay b) => a.date.compareTo(b.date)),
       ) {
    if (!_idPattern.hasMatch(id)) {
      throw ValidationException('Nieprawidłowy identyfikator planu „$id”.');
    }
    if (name.trim().isEmpty) {
      throw const ValidationException('Plan musi mieć nazwę.');
    }
  }

  /// Identyfikator jest też nazwą pliku, stąd ograniczony zestaw znaków.
  static final _idPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  final String id;
  final String name;
  final String description;
  final List<Workout> workouts;

  /// Trener, od którego pochodzi plan; `null` dla własnych planów.
  /// Planu od trenera nie edytuje się, ale można zrobić jego własną kopię.
  final PlanSource? source;

  bool get isFromTrainer => source != null;

  /// Czy asystent progresji podpowiada zmiany w treningach tego planu.
  /// Trener wyłącza go, gdy plan ma być wykonywany dokładnie tak, jak jest
  /// napisany, także u podopiecznych.
  final bool assistantEnabled;

  /// Daty testu, od najwcześniejszej. Taper przed testem nie zależy od
  /// [assistantEnabled]: trener wybiera go przy dacie.
  final List<TestDay> tests;

  /// Najbliższy test, który jeszcze się nie odbył.
  TestDay? nextTestAt(DateTime now) => nextTest(tests, now);

  /// Faza przygotowania do najbliższego testu w dniu [now].
  TaperPhase? taperPhaseAt(DateTime now) => nextTestAt(now)?.phaseAt(now);

  /// Ćwiczenie siłowe o nazwie [name] z treningów planu; `null`, gdy go nie
  /// ma.
  StrengthExercise? strengthExerciseNamed(String name) {
    final key = name.trim().toLowerCase();
    for (final workout in workouts) {
      for (final step in workout.steps) {
        final exercise = step.exercise;
        if (step.recordsResults &&
            exercise is StrengthExercise &&
            exercise.name.trim().toLowerCase() == key) {
          return exercise;
        }
      }
    }
    return null;
  }

  /// Kopia ze zmianami. Z nowym [id] powstaje osobny plan.
  TrainingPlan copyWith({
    String? id,
    String? name,
    String? description,
    List<Workout>? workouts,
    bool? assistantEnabled,
    List<TestDay>? tests,
  }) => TrainingPlan(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    workouts: workouts ?? this.workouts,
    source: source,
    assistantEnabled: assistantEnabled ?? this.assistantEnabled,
    tests: tests ?? this.tests,
  );

  /// Własna kopia, którą można dowolnie zmieniać, także planu od trenera.
  TrainingPlan ownCopy({required String id, required String name}) =>
      TrainingPlan(
        id: id,
        name: name,
        description: description,
        workouts: workouts,
        assistantEnabled: assistantEnabled,
        tests: tests,
      );
}
