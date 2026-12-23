import 'workout_origin.dart';
import 'errors.dart';
import 'exercise.dart';
import 'language.dart';
import 'set_result.dart';
import 'workout_variant.dart';

/// Zapisane serie jednego ćwiczenia.
class ExerciseLog {
  ExerciseLog({
    required this.exerciseName,
    required List<SetResult> results,
    this.exercise,
    this.relief,
  }) : results = List.unmodifiable(results) {
    if (exerciseName.trim().isEmpty) {
      throw ValidationException(
        tr(
          'Wpis musi mieć nazwę ćwiczenia.',
          'The entry must have an exercise name.',
        ),
      );
    }
    if (results.isEmpty) {
      throw ValidationException(
        tr(
          '$exerciseName: wpis bez żadnej serii.',
          '$exerciseName: an entry without any sets.',
        ),
      );
    }
  }

  final String exerciseName;
  final List<SetResult> results;

  /// Ćwiczenie tak, jak było rozpisane w planie w dniu treningu. Pozwala
  /// porównywać tylko serie o tym samym zapisie. `null` we wpisach sprzed
  /// wersji 0.1.6, które go nie zapisywały.
  final Exercise? exercise;

  /// Ułamek, o który ciężar był niższy z powodu ulgi po przerwie; `null`
  /// w zwykłym wpisie.
  final double? relief;

  /// Czy ciężar był celowo niższy po przerwie. Taki wpis nie jest punktem
  /// odniesienia: progresja i szacunek 1RM liczą się od ciężarów sprzed
  /// przerwy.
  bool get isRelieved => relief != null;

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

/// Sprawdza masę ciała wpisaną przez użytkownika.
double checkBodyWeight(double kilograms) {
  if (!(kilograms >= 20 && kilograms <= 400)) {
    throw ValidationException(
      tr(
        'Masa ciała: podaj od 20 do 400 kg.',
        'Body weight: enter 20 to 400 kg.',
      ),
    );
  }
  return kilograms;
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
    this.bodyWeightKg,
    this.variant,
    this.origin,
    this.comment = '',
  }) : logs = List.unmodifiable(logs) {
    if (bodyWeightKg case final weight?) checkBodyWeight(weight);
    if (workoutName.trim().isEmpty) {
      throw ValidationException(
        tr(
          'Wpis musi mieć nazwę treningu.',
          'The entry must have a workout name.',
        ),
      );
    }
    if (finishedAt.isBefore(startedAt)) {
      throw ValidationException(
        tr(
          'Trening nie może skończyć się przed rozpoczęciem.',
          'A workout cannot end before it starts.',
        ),
      );
    }
    if (logs.isEmpty) {
      throw ValidationException(
        tr('Trening nie ma żadnego wyniku.', 'The workout has no results.'),
      );
    }
  }

  final String workoutName;
  final DateTime startedAt;
  final DateTime finishedAt;
  final List<ExerciseLog> logs;

  /// Masa ciała wpisana przed treningiem z ćwiczeniem z masą ciała; `null`,
  /// gdy trening jej nie wymagał.
  final double? bodyWeightKg;

  /// Odmiana treningu, np. lżejszy tydzień albo taper; `null` dla
  /// zwykłego treningu.
  final WorkoutVariant? variant;

  /// Z którego planu i treningu to był wynik; `null` we wpisach sprzed
  /// wersji 0.3.3.
  final WorkoutOrigin? origin;

  /// Komentarz ćwiczącego, np. „Bark bolał w ostatniej serii”; pusty, gdy go
  /// nie ma. Trener widzi go w podsumowaniu tygodnia.
  final String comment;

  /// Dłuższy komentarz niepotrzebnie wydłużałby kod z wynikami.
  static const maxCommentLength = 500;

  /// Czy trening miał celowo mniej pracy niż w planie. Sygnały zastoju
  /// i spadku go pomijają.
  bool get isReduced => variant?.isReduced ?? false;

  Duration get duration => finishedAt.difference(startedAt);

  /// Liczba serii w zwykłych ćwiczeniach. Protokół wytrzymałościowy nie jest
  /// serią, tylko całym treningiem.
  int get totalSets => logs
      .where((log) => log.exercise is! EnduranceExercise)
      .fold(0, (sum, log) => sum + log.setCount);

  CompletedWorkout withComment(String comment) =>
      _copy(comment: comment.trim());

  /// Ten sam trening bez masy ciała, gdy podopieczny jej nie wysyła.
  CompletedWorkout withoutBodyWeight() => _copy(keepsBodyWeight: false);

  CompletedWorkout _copy({String? comment, bool keepsBodyWeight = true}) =>
      CompletedWorkout(
        workoutName: workoutName,
        startedAt: startedAt,
        finishedAt: finishedAt,
        logs: logs,
        bodyWeightKg: keepsBodyWeight ? bodyWeightKg : null,
        variant: variant,
        origin: origin,
        comment: comment ?? this.comment,
      );
}
