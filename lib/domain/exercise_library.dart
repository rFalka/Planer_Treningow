import 'exercise.dart';
import 'training_plan.dart';
import 'workout.dart';

/// Ćwiczenia użyte już w planach, do ponownego wykorzystania.
///
/// Trener często powtarza ćwiczenie z tymi samymi uwagami. Wybranie go z listy
/// oszczędza przepisywania, a jednakowe nazwy ułatwią później śledzenie
/// postępów.
class ExerciseLibrary {
  /// Przy powtórzonej nazwie zostaje pierwsze wystąpienie, dlatego plany
  /// podaje się od najważniejszego. Zmian tygodniowych biblioteka nie
  /// podpowiada, bo pasują tylko do bloku, w którym powstały.
  ///
  /// Trening wytrzymałościowy ma osobny formularz, więc [isEndurance] wybiera
  /// albo same protokoły, albo wszystko poza nimi. Gdy pod tą samą nazwą jest
  /// zwykłe ćwiczenie i technika specjalistyczna, pierwszeństwo ma to, które
  /// pasuje do [prefers].
  ExerciseLibrary(
    Iterable<TrainingPlan> plans,
    WorkoutPhase phase, {
    bool isEndurance = false,
    bool Function(Exercise exercise)? prefers,
  }) {
    final exercises = [
      for (final plan in plans)
        for (final workout in plan.workouts)
          for (final exercise in workout.exercisesIn(phase))
            if ((exercise is EnduranceExercise) == isEndurance) exercise,
    ];
    for (final exercise in [
      if (prefers != null) ...exercises.where(prefers),
      ...exercises,
    ]) {
      _byName.putIfAbsent(
        exercise.name.toLowerCase(),
        () => exercise.inWeek(1),
      );
    }
  }

  static const _limit = 6;

  final Map<String, Exercise> _byName = {};

  /// Najlepiej pasujące ćwiczenia: najpierw te, których nazwa zaczyna się od
  /// [query], potem te, które zawierają go w środku.
  List<Exercise> search(String query) {
    final text = query.trim().toLowerCase();
    if (text.isEmpty) return const [];
    final matching = _byName.entries.where((entry) => entry.key.contains(text));
    return [
      ...matching.where((entry) => entry.key.startsWith(text)),
      ...matching.where((entry) => !entry.key.startsWith(text)),
    ].take(_limit).map((entry) => entry.value).toList();
  }
}
