import 'workout_origin.dart';
import 'endurance_result.dart';
import 'errors.dart';
import 'exercise.dart';
import 'heart_rate_track.dart';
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
  int get setCount => setNumber(results.length - 1);

  /// Czy wszystkie serie, od których zależy progresja, wyszły w całości: na
  /// górnej granicy i z RIR nie niższym niż w planie z tamtego dnia. Bez
  /// rozpisu ćwiczenia nie da się tego powiedzieć.
  bool get isFullyDone {
    final planned = exercise;
    if (planned == null) return false;
    var leading = 0;
    for (final (index, result) in results.indexed) {
      final set = setNumber(index) - 1;
      if (!planned.leadsProgress(set)) continue;
      leading++;
      if (!planned.reachedTop(result)) return false;
      final target = planned.reserveForSet(set);
      if (target != null && (result.reserve ?? -1) < target) return false;
    }
    return leading >= planned.leadingResults;
  }

  /// Numer serii wyniku [index], licząc od 1. Wpisy sprzed wersji 0.1.6 nie
  /// mają rozpisu ćwiczenia, ale obie strony miały w nich zawsze tyle samo
  /// serii.
  int setNumber(int index) {
    if (results[index].side == null) return index + 1;
    return (exercise?.setOfResult(index) ?? index ~/ 2) + 1;
  }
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
    this.heartRate,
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

  /// Tętno z zegarka z czasu protokołów; `null`, gdy nie dołączono pliku.
  /// Jest jedno na trening, bo zegarek zapisuje cały trening w jednym pliku.
  final HeartRateTrack? heartRate;

  /// Wyniki protokołów wytrzymałościowych.
  Iterable<EnduranceResult> get endurance => logs
      .where((log) => log.exercise is EnduranceExercise)
      .expand((log) => log.results)
      .whereType<EnduranceResult>();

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

  /// Trening z tętnem [track]; `null` je usuwa.
  CompletedWorkout withHeartRate(HeartRateTrack? track) =>
      _copy(heartRate: () => track);

  /// Trening z dopisanym ćwiczeniem [log], które skończyło się o [finishedAt],
  /// np. protokołem zrobionym po siłowni samym zegarkiem.
  CompletedWorkout withLog(ExerciseLog log, {required DateTime finishedAt}) =>
      _copy(
        logs: [...logs, log],
        finishedAt: finishedAt.isAfter(this.finishedAt) ? finishedAt : null,
      );

  /// Fragment [track] z czasu protokołów, z zapasem na tętno tuż przed nimi
  /// i spadek po ostatnim odcinku; `null`, gdy zegarek mierzył kiedy indziej.
  ///
  /// Reszta pliku, np. ćwiczenia siłowe, niepotrzebnie wydłużałaby kod
  /// z wynikami.
  HeartRateTrack? heartRateFrom(HeartRateTrack track) {
    final results = endurance;
    if (results.isEmpty) return null;
    final from = results
        .map((result) => result.startedAt)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final to = results
        .map((result) => result.endedAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    return track.cutAround(from, to);
  }

  /// Ten sam trening bez masy ciała, gdy podopieczny jej nie wysyła.
  CompletedWorkout withoutBodyWeight() => _copy(keepsBodyWeight: false);

  CompletedWorkout _copy({
    String? comment,
    bool keepsBodyWeight = true,
    HeartRateTrack? Function()? heartRate,
    List<ExerciseLog>? logs,
    DateTime? finishedAt,
  }) => CompletedWorkout(
    workoutName: workoutName,
    startedAt: startedAt,
    finishedAt: finishedAt ?? this.finishedAt,
    logs: logs ?? this.logs,
    bodyWeightKg: keepsBodyWeight ? bodyWeightKg : null,
    variant: variant,
    origin: origin,
    comment: comment ?? this.comment,
    heartRate: heartRate == null ? this.heartRate : heartRate(),
  );
}
