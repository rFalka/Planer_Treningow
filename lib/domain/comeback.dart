import 'dart:math' as math;

import 'exercise.dart';
import 'formatting.dart';
import 'language.dart';
import 'lighter_week.dart';
import 'set_result.dart';
import 'training_break.dart';
import 'workout.dart';

/// Powrót po przerwie w treningach: ciężary niższe niż przed przerwą, z ulgą
/// malejącą co tydzień o 5%.
///
/// Zasada trenera: kto wraca z ulgą 17,5%, ma kolejno −17,5%, −12,5%, −7,5%,
/// −2,5%, a w piątym tygodniu pełne ciężary. Procent liczy się zawsze od
/// ciężarów sprzed przerwy, a tygodnie od pierwszego treningu po powrocie,
/// więc wszystkie treningi w tygodniu mają tę samą ulgę.
class Comeback {
  const Comeback._({
    required this.since,
    required this.pause,
    required this.startReduction,
  });

  /// Ostatni powrót według dat treningów [workouts] i dzisiejszego [today];
  /// `null`, gdy nie było przerwy. Ulga mogła się już skończyć
  /// ([reductionAt] równe 0).
  ///
  /// Przerwa w trakcie ulgi dodaje się do tego, co po niej zostało, czyli do
  /// ulgi z następnego tygodnia. Dzięki temu osoba, która opuści tydzień,
  /// powtarza ten sam poziom, zamiast schodzić coraz niżej.
  static Comeback? latest(Iterable<DateTime> workouts, DateTime today) {
    final dates = [
      for (final date in workouts)
        if (date.isBefore(today)) date,
    ]..sort();
    Comeback? comeback;
    DateTime? last;
    for (final date in [...dates, today]) {
      if (TrainingBreak.between(last, date) case final pause?) {
        final left = switch (comeback) {
          final earlier? => earlier._reductionInWeek(earlier.weekAt(last!) + 1),
          null => 0.0,
        };
        comeback = Comeback._(
          since: date,
          pause: pause,
          startReduction: math.min(
            TrainingBreak.maxReduction,
            left + pause.reduction,
          ),
        );
      }
      last = date;
    }
    return comeback;
  }

  /// O tyle najwyżej maleje ulga z tygodnia na tydzień.
  static const weeklyStep = 0.05;

  /// Pierwszy trening po przerwie.
  final DateTime since;
  final TrainingBreak pause;

  /// Ulga w pierwszym tygodniu.
  final double startReduction;

  /// Liczba tygodni z ulgą, np. 4 przy 17,5%.
  int get weeks => (startReduction / weeklyStep - _tolerance).ceil();

  /// Tydzień od powrotu, licząc od 1; zmienia się co 7 dni od [since].
  int weekAt(DateTime date) => calendarDays(since, date) ~/ 7 + 1;

  /// Ułamek, o który ciężary w dniu [date] są niższe niż przed przerwą;
  /// 0 po zakończeniu ulgi.
  double reductionAt(DateTime date) => _reductionInWeek(weekAt(date));

  /// Czy w dniu [date] jest też mniej serii: w pierwszym tygodniu po przerwie
  /// od 2 tygodni. Wytyczne NSCA i CSCCa o powrocie do treningów ograniczają
  /// wtedy przede wszystkim objętość.
  bool hasFewerSetsAt(DateTime date) => pause.weeks >= 2 && weekAt(date) == 1;

  /// Trening z liczbą serii na pierwszy tydzień. Rozgrzewka zostaje.
  static Workout trim(Workout workout) => Workout(
    name: workout.name,
    description: workout.description,
    warmUp: workout.exercisesIn(WorkoutPhase.warmUp),
    mainExercises: [
      for (final exercise in workout.exercisesIn(WorkoutPhase.main))
        trimExercise(exercise),
    ],
  );

  /// Ćwiczenie bez ostatnich serii, bo to one są najcięższe.
  static Exercise trimExercise(Exercise exercise) {
    final sets = LighterWeek.resize(exercise, setsFor);
    if (sets == exercise.sets) return exercise;
    final targets = exercise.reserveTargets.take(sets).toList();
    return exercise.copyWith(
      sets: sets,
      sideSets: exercise.sideSets?.map(setsFor),
      reserveTargets: targets,
      amrapSets: {
        for (final position in exercise.amrapSets)
          if (position < targets.length) position,
      },
    );
  }

  /// Ok. 1/3 serii mniej, ale nie mniej niż 2 (o ile plan miał co najmniej
  /// 2), np. 3 → 2, 4 → 3, 5 → 3.
  static int setsFor(int sets) => sets <= 2 ? sets : sets - (sets / 3).round();

  double _reductionInWeek(int week) {
    final left = startReduction - weeklyStep * (week - 1);
    return left < _tolerance ? 0 : left;
  }

  /// Ulga na dziś w słowach, np. „−12,5% po 37 dniach przerwy (tydzień
  /// 2 z 4)”; z [fewerSets] mówi też o mniejszej liczbie serii.
  String describe(DateTime date, {bool fewerSets = false}) => [
    tr(
      '−${formatPercent(reductionAt(date))}%'
          '${fewerSets ? ' i mniej serii' : ''} po ${pause.days} dniach przerwy',
      '−${formatPercent(reductionAt(date))}%${fewerSets ? ' and fewer sets' : ''} '
          'after a ${pause.days}-day break',
    ),
    if (weeks > 1)
      tr(
        '(tydzień ${weekAt(date)} z $weeks)',
        '(week ${weekAt(date)} of $weeks)',
      ),
  ].join(' ');

  /// Co będzie w kolejnych tygodniach, np. „Za 7 dni −12,5%, potem −7,5%
  /// i −2,5%, a w 5. tygodniu pełne ciężary.”.
  String get plan {
    final next = [
      for (var week = 2; week <= weeks; week++)
        '−${formatPercent(_reductionInWeek(week))}%',
    ];
    if (next.isEmpty) {
      return tr('Za 7 dni pełne ciężary.', 'Full weights again in 7 days.');
    }
    final later = next.skip(1).toList();
    final laterText = switch (later) {
      [] => '',
      [final only] => tr(', potem $only', ', then $only'),
      _ => tr(
        ', potem ${later.take(later.length - 1).join(', ')} '
            'i ${later.last}',
        ', then ${later.take(later.length - 1).join(', ')} and '
            '${later.last}',
      ),
    };
    return tr(
      'Za 7 dni ${next.first}$laterText, a w ${weeks + 1}. tygodniu '
          'pełne ciężary.',
      'In 7 days ${next.first}$laterText, and full weights in '
          'week ${weeks + 1}.',
    );
  }

  /// Ułamki takie jak 0,175 − 3 × 0,05 nie są w pamięci dokładne.
  static const _tolerance = 1e-9;
}

/// Ulga po przerwie w jednym ćwiczeniu dzisiejszego treningu.
class Relief {
  const Relief({required this.reduction, required this.fullWeightKg});

  /// Ułamek, o który ciężar jest niższy niż przed przerwą.
  final double reduction;

  /// Najwyższy ciężar bez ulgi; w ćwiczeniu z masą ciała samo obciążenie.
  final double fullWeightKg;

  /// Czy serie [results] rzeczywiście były lżejsze. Kto mimo ulgi wziął
  /// pełny ciężar, kończy ją w tym ćwiczeniu: jego wynik jest znów punktem
  /// odniesienia i progresja rusza od niego.
  ///
  /// Sama masa ciała (0 kg) nie da się zmniejszyć, więc zawsze liczy się
  /// jako ulga.
  bool wasTaken(Iterable<SetResult> results) => results.every((result) {
    final weight = result.weightKg ?? 0;
    return weight == 0 || weight < fullWeightKg;
  });
}
