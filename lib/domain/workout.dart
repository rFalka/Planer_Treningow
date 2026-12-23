import 'errors.dart';
import 'exercise.dart';
import 'exercise_blocks.dart';
import 'language.dart';
import 'weekday.dart';

enum WorkoutPhase {
  warmUp('Rozgrzewka', 'Warm-up'),
  main('Część główna', 'Main part');

  const WorkoutPhase(this._polish, this._english);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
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
    this.day,
    List<Exercise> warmUp = const [],
    List<Exercise> mainExercises = const [],
  }) : steps = List.unmodifiable([
         for (final exercise in warmUp)
           WorkoutStep(WorkoutPhase.warmUp, exercise),
         for (final exercise in mainExercises.withSupersetsOrdered())
           WorkoutStep(WorkoutPhase.main, exercise),
       ]) {
    if (name.trim().isEmpty) {
      throw ValidationException(
        tr('Trening musi mieć nazwę.', 'The workout must have a name.'),
      );
    }
  }

  final String name;
  final String description;

  /// Dzień, na który trening jest przewidziany; `null`, gdy można go zrobić
  /// dowolnego dnia. Dzień niczego nie blokuje: mówi tylko, kiedy tydzień
  /// jest gotowy do wysłania trenerowi.
  final Weekday? day;

  /// Dzień i opis pod nazwą, np. „Środa · Nacisk na przysiad”. Dnia nie
  /// powtarza, gdy jest już w nazwie.
  String get caption => [
    if (day case final day?
        when !name.toLowerCase().contains(day.label.toLowerCase()))
      day.label,
    if (description.isNotEmpty) description,
  ].join(' · ');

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

  /// Trening w postaci na tydzień [week] bloku, licząc od 1.
  Workout inWeek(int week) =>
      steps.every((step) => step.exercise.changes.isEmpty)
      ? this
      : withExercises(WorkoutPhase.main, [
          for (final exercise in exercisesIn(WorkoutPhase.main))
            exercise.inWeek(week),
        ]);

  /// Kopia ze zmianami; [day] podaje się jako funkcję, bo `null` też jest
  /// wartością.
  Workout copyWith({
    String? name,
    String? description,
    Weekday? Function()? day,
  }) => Workout(
    name: name ?? this.name,
    description: description ?? this.description,
    day: day == null ? this.day : day(),
    warmUp: exercisesIn(WorkoutPhase.warmUp),
    mainExercises: exercisesIn(WorkoutPhase.main),
  );

  /// Ten sam trening z inną listą ćwiczeń w jednej części.
  Workout withExercises(WorkoutPhase phase, List<Exercise> exercises) =>
      Workout(
        name: name,
        description: description,
        day: day,
        warmUp: phase == WorkoutPhase.warmUp
            ? exercises
            : exercisesIn(WorkoutPhase.warmUp),
        mainExercises: phase == WorkoutPhase.main
            ? exercises
            : exercisesIn(WorkoutPhase.main),
      );
}
