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

  /// RIR na lżejszy tydzień: pierwsza wartość z planu i ostatnie
  /// z pozostałych, każda o 2 wyżej, np. 2-2-2-1-1 → 4-3-3.
  static List<int> reserveFor(List<int> targets, int sets) {
    if (targets.length <= 1) {
      return [for (final reserve in targets) reserve + reserveIncrease];
    }
    return [
      targets.first + reserveIncrease,
      for (final reserve in targets.sublist(targets.length - (sets - 1)))
        reserve + reserveIncrease,
    ];
  }

  /// Technika z około połową pracy, gdy ćwiczenie ma jedną serię: wtedy nie
  /// ma całych serii do ujęcia.
  static Exercise halveSingleSet(Exercise exercise) =>
      exercise is SpecialExercise && exercise.sets == 1
      ? exercise.copyWith(technique: exercise.technique.halved)
      : exercise;

  /// Ćwiczenie na lżejszy tydzień. RIR podnosi się tylko w zwykłych
  /// ćwiczeniach na powtórzenia, bo tylko dla nich da się policzyć lżejszy
  /// ciężar; w ćwiczeniach na czas, na dystans i techniką specjalistyczną
  /// zmienia się liczba serii, a trening wytrzymałościowy ma około połowy
  /// odcinków albo czasu.
  static Exercise lighten(Exercise exercise) {
    if (exercise is EnduranceExercise) return exercise.halved;
    final sets = setsFor(exercise.sets);
    final targets = exercise.reserveTargets;
    final List<int> reserve;
    if (exercise is StrengthExercise) {
      reserve = reserveFor(targets, sets);
    } else if (targets.length <= 1) {
      reserve = targets;
    } else {
      reserve = [
        targets.first,
        ...targets.sublist(targets.length - (sets - 1)),
      ];
    }
    return halveSingleSet(exercise).copyWith(
      sets: sets,
      sideSets: exercise.sideSets?.map(setsFor),
      reserveTargets: reserve,
      amrapSets: const {},
    );
  }
}
