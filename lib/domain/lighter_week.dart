import 'exercise.dart';
import 'workout.dart';
import 'workout_variant.dart';

/// Lżejszy tydzień (deload): mniej serii i więcej zapasu przy tych samych
/// powtórzeniach, bez przerwy w treningach.
///
/// Zasady trenera: serie mniej więcej o połowę, ale nie mniej niż 2 (o ile
/// plan miał co najmniej 2), RIR o 2 wyżej, powtórzenia bez zmian, bez
/// serii do upadku, a ćwiczenia izolowane się pomija. Ćwiczenia
/// wielostawowe zostają, żeby utrzymać częstotliwość.
abstract final class LighterWeek {
  static const reserveIncrease = 2;

  /// Trening na lżejszy tydzień. Rozgrzewka zostaje bez zmian. Gdy
  /// w części głównej są same izolacje, zostają wszystkie.
  static Workout apply(Workout workout) =>
      reshape(workout, WorkoutVariant.lighter, lighten);

  /// Trening z [variant] w nazwie, bez izolacji i z ćwiczeniami głównymi
  /// zmienionymi przez [change].
  static Workout reshape(
    Workout workout,
    WorkoutVariant variant,
    Exercise Function(Exercise) change,
  ) {
    final main = workout.exercisesIn(WorkoutPhase.main);
    final kept = main.where((exercise) => !exercise.isIsolation).toList();
    return Workout(
      name: '${workout.name} · ${variant.label}',
      description: workout.description,
      warmUp: workout.exercisesIn(WorkoutPhase.warmUp),
      mainExercises: [
        for (final exercise in kept.isEmpty ? main : kept) change(exercise),
      ],
    );
  }

  /// Pozycje RIR na [sets] serii: pierwsza z planu i ostatnie, z informacją,
  /// czy pozycja była serią do upadku.
  static List<({int reserve, bool amrap})> pick(Exercise exercise, int sets) {
    final targets = [
      for (final (position, reserve) in exercise.reserveTargets.indexed)
        (reserve: reserve, amrap: exercise.amrapSets.contains(position)),
    ];
    if (targets.length <= 1) return targets;
    return [targets.first, ...targets.sublist(targets.length - (sets - 1))];
  }

  /// Liczba serii na lżejszy tydzień, np. 5 → 3, 4 → 2, 1 → 1.
  static int setsFor(int sets) {
    final half = (sets + 1) ~/ 2;
    final floor = sets < 2 ? sets : 2;
    return half > floor ? half : floor;
  }

  /// Liczba serii ćwiczenia, gdy [change] zmienia te robocze. Serie w drodze
  /// do najcięższej zostają, tak jak rozgrzewkowe.
  static int resize(Exercise exercise, int Function(int sets) change) =>
      exercise.setsBeforeTop + change(exercise.sets - exercise.setsBeforeTop);

  /// Ćwiczenie z mniejszą liczbą serii roboczych, z RIR zmienionym przez
  /// [reserve] i bez serii do upadku; [reserve] dostaje RIR z planu i to, czy
  /// seria była do upadku. Gdy seria jest jedna, ma około połowy pracy.
  static Exercise shorten(
    Exercise exercise, {
    required int Function(int reserve, bool wasAmrap) reserve,
  }) {
    final sets = resize(exercise, setsFor);
    final base = exercise.sets == 1 ? exercise.withHalfSet : exercise;
    final shorter = base.copyWith(
      sets: sets,
      sideSets: exercise.sideSets?.map(setsFor),
      reserveTargets: [
        for (final target in pick(exercise, sets))
          reserve(target.reserve, target.amrap),
      ],
      amrapSets: const {},
    );
    return shorter is StrengthExercise
        ? shorter.copyWith(pattern: shorter.pattern?.withReserve(reserve))
        : shorter;
  }

  /// Ćwiczenie na lżejszy tydzień. RIR podnosi się tylko tam, gdzie z 1RM da
  /// się policzyć lżejszy ciężar; w ćwiczeniach na czas, na dystans i techniką
  /// specjalistyczną zmienia się liczba serii, a trening wytrzymałościowy ma
  /// około połowy odcinków albo czasu.
  static Exercise lighten(Exercise exercise) {
    if (exercise is EnduranceExercise) return exercise.halved;
    final increase = exercise.loadReps == null ? 0 : reserveIncrease;
    return shorten(exercise, reserve: (reserve, _) => reserve + increase);
  }
}
