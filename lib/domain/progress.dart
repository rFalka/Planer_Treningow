import 'completed_workout.dart';
import 'errors.dart';
import 'exercise.dart';
import 'set_result.dart';

/// Szacowany ciężar na jedno powtórzenie (1RM) wzorem Epleya.
///
/// Zapas dolicza się do powtórzeń: 8 powt. z RIR 2 to wysiłek zbliżony do
/// 10 powt. do upadku. Jedno powtórzenie bez zapasu to sam ciężar.
double estimateOneRepMax(double weightKg, int reps, {int reserve = 0}) {
  if (weightKg < 0 || reps < 1 || reserve < 0) {
    throw const ValidationException(
      'Do 1RM potrzebny jest ciężar i co najmniej 1 powtórzenie.',
    );
  }
  final total = reps + reserve;
  return total == 1 ? weightKg : weightKg * (1 + total / 30);
}

/// Ciężar na [reps] powtórzeń do upadku przy danym 1RM, odwrotnie niż
/// [estimateOneRepMax].
double weightForReps(double oneRepMaxKg, int reps) {
  if (reps < 1) {
    throw const ValidationException('Podaj co najmniej 1 powtórzenie.');
  }
  return reps == 1 ? oneRepMaxKg : oneRepMaxKg / (1 + reps / 30);
}

/// Wynik ćwiczenia z wcześniejszego treningu, z którym porównuje się
/// dzisiejsze serie.
class PreviousPerformance {
  const PreviousPerformance({
    required this.date,
    required this.log,
    required this.isComparable,
    this.weightIncreaseKg,
  });

  final DateTime date;
  final ExerciseLog log;

  /// Czy poprzednio seria miała ten sam zapis: liczbę serii i cel. Tylko
  /// wtedy aplikacja podpowiada ciężar.
  final bool isComparable;

  /// O ile podbić dziś ciężar; `null`, gdy poprzedni wynik nie daje do tego
  /// podstaw.
  final double? weightIncreaseKg;

  /// Wynik serii [setIndex] (licząc od zera) dla strony [side]; `null`,
  /// gdy poprzednio tej serii nie było.
  SetResult? resultFor(int setIndex, {Side? side}) {
    final inSet = [
      for (final (index, result) in log.results.indexed)
        if (log.setNumber(index) == setIndex + 1) result,
    ];
    if (inSet.isEmpty) return null;
    return inSet.firstWhere(
      (result) => result.side == side,
      orElse: () => inSet.first,
    );
  }

  /// Ciężar na serię [setIndex]: tyle co poprzednio plus ewentualny skok;
  /// `null`, gdy wynik jest nieporównywalny albo był bez ciężaru.
  double? suggestedWeight(int setIndex, {Side? side}) {
    if (!isComparable) return null;
    final weight = resultFor(setIndex, side: side)?.weightKg;
    if (weight == null) return null;
    return weight + (weightIncreaseKg ?? 0);
  }
}

/// Ciężar, który formularz podpowiada na początek serii [setIndex].
///
/// Pierwsza seria bierze ciężar docelowy z rozgrzewki, a bez niego ciężar
/// z poprzedniego razu. Kolejne serie idą za poprzednim razem, dopóki
/// użytkownik trzyma się podpowiedzi; gdy zmieni ciężar, dalej podpowiada
/// się jego ciężar.
double? suggestWeight({
  required List<SetResult> today,
  required int setIndex,
  PreviousPerformance? previous,
  Side? side,
  double? targetWeightKg,
}) {
  if (today.isEmpty) {
    return targetWeightKg ?? previous?.suggestedWeight(0, side: side);
  }
  final last = today.last;
  final lastWeight = last.weightKg;
  final expected = previous?.suggestedWeight(setIndex - 1, side: last.side);
  if (lastWeight != null &&
      expected != null &&
      (lastWeight - expected).abs() < 0.001) {
    return previous?.suggestedWeight(setIndex, side: side) ?? lastWeight;
  }
  return lastWeight;
}

/// Jeden trening w historii ćwiczenia.
class ExerciseEntry {
  const ExerciseEntry({
    required this.date,
    required this.workoutName,
    required this.log,
    this.bodyWeightKg,
  });

  final DateTime date;
  final String workoutName;
  final ExerciseLog log;

  /// Masa ciała z dnia treningu; `null`, gdy jej nie wpisano.
  final double? bodyWeightKg;

  /// Czy ciężar serii to masa ciała plus obciążenie.
  bool get usesBodyweight => log.exercise?.usesBodyweight ?? false;

  /// Ciężar, który podniesiono w serii: w ćwiczeniu z masą ciała masa ciała
  /// plus obciążenie. `null`, gdy go nie znamy.
  double? loadOf(SetResult result) {
    if (!usesBodyweight) return result.weightKg;
    final body = bodyWeightKg;
    // Zaokrąglenie usuwa ogony sumy liczb zmiennoprzecinkowych (80,3 + 22,5).
    return body == null
        ? null
        : ((body + (result.weightKg ?? 0)) * 100).round() / 100;
  }

  /// Największy ciężar w tym treningu; `null`, gdy serie były bez ciężaru.
  double? get heaviestKg {
    double? heaviest;
    for (final result in log.results) {
      final weight = loadOf(result);
      if (weight != null && (heaviest == null || weight > heaviest)) {
        heaviest = weight;
      }
    }
    return heaviest;
  }

  /// Szacowany 1RM z najlepszej serii; `null`, gdy nie ma serii
  /// powtórzeń z ciężarem.
  double? get estimatedOneRepMaxKg {
    double? best;
    for (final result in log.results) {
      final weight = loadOf(result);
      if (weight == null ||
          result.measure != Measure.reps ||
          result.value < 1) {
        continue;
      }
      final estimate = estimateOneRepMax(
        weight,
        result.value,
        reserve: result.reserve ?? 0,
      );
      if (best == null || estimate > best) best = estimate;
    }
    return best;
  }
}

/// Wszystkie treningi jednego ćwiczenia, od najnowszego.
class ExerciseSummary {
  ExerciseSummary({required this.name, required List<ExerciseEntry> entries})
    : entries = List.unmodifiable(entries);

  /// Nazwa w pisowni z ostatniego treningu.
  final String name;
  final List<ExerciseEntry> entries;

  ExerciseEntry get latest => entries.first;

  /// Czy jest choć jedna seria z ciężarem, czyli jest co pokazać na
  /// wykresie.
  bool get hasWeights => entries.any((entry) => entry.heaviestKg != null);
}

/// Historia ćwiczeń zebrana ze wszystkich treningów.
///
/// Ćwiczenie rozpoznaje się po nazwie, bez względu na wielkość liter
/// i nadmiarowe spacje, bo historia nie odwołuje się do planów.
class TrainingHistory {
  TrainingHistory(Iterable<CompletedWorkout> workouts)
    : _workouts = workouts.toList()
        ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

  final List<CompletedWorkout> _workouts;

  static String _key(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Ostatni wynik [exercise] o tym samym zapisie serii, a gdy takiego nie
  /// ma, po prostu ostatni; `null`, gdy ćwiczenia nie ma w historii.
  PreviousPerformance? previousFor(Exercise exercise) {
    final key = _key(exercise.name);
    PreviousPerformance? latest;
    for (final workout in _workouts) {
      for (final log in workout.logs) {
        if (_key(log.exerciseName) != key) continue;
        final planned = log.exercise;
        if (planned != null && planned.hasSameSetsAs(exercise)) {
          return PreviousPerformance(
            date: workout.startedAt,
            log: log,
            isComparable: true,
            weightIncreaseKg: _increase(exercise, planned, log),
          );
        }
        latest ??= PreviousPerformance(
          date: workout.startedAt,
          log: log,
          isComparable: false,
        );
      }
    }
    return latest;
  }

  /// Skok ciężaru, gdy poprzednio wszystkie serie były na górnej granicy
  /// zakresu, z ciężarem i z zapasem nie mniejszym niż w planie.
  static double? _increase(
    Exercise exercise,
    Exercise planned,
    ExerciseLog log,
  ) {
    if (!exercise.tracksWeight) return null;
    final expected = planned.sets * (planned.perSide ? 2 : 1);
    if (log.results.length < expected) return null;
    for (final (index, result) in log.results.indexed) {
      if (result.weightKg == null || result.value < planned.goalMax) {
        return null;
      }
      final target = planned.reserveForSet(log.setNumber(index) - 1);
      if (target != null && (result.reserve ?? -1) < target) return null;
    }
    return exercise.weightStepKg;
  }

  /// Ćwiczenia z historii, od ostatnio robionego.
  List<ExerciseSummary> get exercises {
    final byKey = <String, List<ExerciseEntry>>{};
    for (final workout in _workouts) {
      for (final log in workout.logs) {
        byKey
            .putIfAbsent(_key(log.exerciseName), () => [])
            .add(
              ExerciseEntry(
                date: workout.startedAt,
                workoutName: workout.workoutName,
                log: log,
                bodyWeightKg: workout.bodyWeightKg,
              ),
            );
      }
    }
    return [
      for (final entries in byKey.values)
        ExerciseSummary(name: entries.first.log.exerciseName, entries: entries),
    ];
  }

  /// Wpisy masy ciała, od najnowszego.
  List<({DateTime date, double kilograms})> get bodyWeights => [
    for (final workout in _workouts)
      if (workout.bodyWeightKg case final kilograms?)
        (date: workout.startedAt, kilograms: kilograms),
  ];

  /// Ostatnio wpisana masa ciała; `null`, gdy nie było jeszcze wpisu.
  double? get latestBodyWeightKg => bodyWeights.firstOrNull?.kilograms;

  /// Historia ćwiczenia o nazwie [name]; `null`, gdy go nie ma.
  ExerciseSummary? exerciseNamed(String name) {
    final key = _key(name);
    for (final summary in exercises) {
      if (_key(summary.name) == key) return summary;
    }
    return null;
  }
}
