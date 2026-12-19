import 'errors.dart';
import 'exercise.dart';
import 'set_result.dart';

/// Zapisane serie jednego ćwiczenia.
class ExerciseLog {
  ExerciseLog({
    required this.exerciseName,
    required List<SetResult> results,
    this.exercise,
  }) : results = List.unmodifiable(results) {
    if (exerciseName.trim().isEmpty) {
      throw const ValidationException('Wpis musi mieć nazwę ćwiczenia.');
    }
    if (results.isEmpty) {
      throw ValidationException('$exerciseName: wpis bez żadnej serii.');
    }
  }

  final String exerciseName;
  final List<SetResult> results;

  /// Ćwiczenie tak, jak było rozpisane w planie w dniu treningu. Pozwala
  /// porównywać tylko serie o tym samym zapisie. `null` we wpisach sprzed
  /// wersji 0.1.6, które go nie zapisywały.
  final Exercise? exercise;

  /// Liczba serii. W ćwiczeniu jednostronnym seria to wynik obu stron,
  /// a sama pierwsza strona też liczy się jako seria.
  int get setCount {
    final sided = results.where((result) => result.side != null).length;
    return results.length - sided + (sided + 1) ~/ 2;
  }

  /// Numer serii wyniku [index], licząc od 1.
  int setNumber(int index) =>
      results[index].side == null ? index + 1 : index ~/ 2 + 1;
}

/// Ukończony trening w postaci, w jakiej trafia do historii.
///
/// Zawiera nazwy, a nie odwołania do planu, dlatego późniejsza zmiana planu
/// nie zmienia historii.
class CompletedWorkout {
  CompletedWorkout({
    required this.workoutName,
    required this.startedAt,
    required this.finishedAt,
    required List<ExerciseLog> logs,
  }) : logs = List.unmodifiable(logs) {
    if (workoutName.trim().isEmpty) {
      throw const ValidationException('Wpis musi mieć nazwę treningu.');
    }
    if (finishedAt.isBefore(startedAt)) {
      throw const ValidationException(
        'Trening nie może skończyć się przed rozpoczęciem.',
      );
    }
    if (logs.isEmpty) {
      throw const ValidationException('Trening nie ma żadnego wyniku.');
    }
  }

  final String workoutName;
  final DateTime startedAt;
  final DateTime finishedAt;
  final List<ExerciseLog> logs;

  Duration get duration => finishedAt.difference(startedAt);

  int get totalSets => logs.fold(0, (sum, log) => sum + log.setCount);
}
