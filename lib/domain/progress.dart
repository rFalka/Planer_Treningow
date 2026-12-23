import 'dart:math' as math;

import 'comeback.dart';
import 'completed_workout.dart';
import 'errors.dart';
import 'exercise.dart';
import 'formatting.dart';
import 'language.dart';
import 'set_result.dart';
import 'workout_variant.dart';

/// Szacowany ciężar na jedno powtórzenie (1RM) wzorem Epleya.
///
/// Zapas dolicza się do powtórzeń: 8 powt. z RIR 2 to wysiłek zbliżony do
/// 10 powt. do upadku. Jedno powtórzenie bez zapasu to sam ciężar.
double estimateOneRepMax(double weightKg, int reps, {int reserve = 0}) {
  if (weightKg < 0 || reps < 1 || reserve < 0) {
    throw ValidationException(
      tr(
        'Do 1RM potrzebny jest ciężar i co najmniej 1 powtórzenie.',
        '1RM needs a weight and at least 1 rep.',
      ),
    );
  }
  final total = reps + reserve;
  return total == 1 ? weightKg : weightKg * (1 + total / 30);
}

/// Ciężar na [reps] powtórzeń do upadku przy danym 1RM, odwrotnie niż
/// [estimateOneRepMax].
double weightForReps(double oneRepMaxKg, int reps) {
  if (reps < 1) {
    throw ValidationException(
      tr('Podaj co najmniej 1 powtórzenie.', 'Enter at least 1 rep.'),
    );
  }
  return reps == 1 ? oneRepMaxKg : oneRepMaxKg / (1 + reps / 30);
}

/// Co asystent podpowiada na dzisiejszy trening.
enum AdviceKind {
  /// Ciężar w górę o jeden lub dwa skoki.
  increase,

  /// Ten sam ciężar, o powtórzenie więcej w każdej serii.
  addReps,

  /// Ciężar w dół o skok.
  decrease,

  /// Ciężar wyliczony z szacunku 1RM.
  load,

  /// Tygodnie po przerwie: ciężary sprzed przerwy pomniejszone o procent,
  /// a po zakończeniu ulgi te same co przed przerwą.
  comeback,
}

/// Podpowiedź asystenta dla jednego ćwiczenia.
class WeightAdvice {
  const WeightAdvice._(
    this.kind, {
    this.changeKg = 0,
    this.loadKg,
    this.goalMax,
    this.note,
    this.reduction = 0,
    this.stepKg = Exercise.defaultWeightStepKg,
    this.bodyKg = 0,
    this.relief,
  });

  /// Skok w górę; [isBig], gdy model widzi duży zapas i skok jest podwójny,
  /// a [isWholeSet] w technikach, które zamiast zakresu mają całą serię do
  /// zrobienia.
  factory WeightAdvice.increase(
    double kg, {
    bool isBig = false,
    bool isWholeSet = false,
  }) => WeightAdvice._(
    AdviceKind.increase,
    changeKg: kg,
    note: isBig
        ? tr(
            '+${formatWeight(kg)} kg: poprzednio wszystkie serie na górze '
                'zakresu z dużym zapasem',
            '+${formatWeight(kg)} kg: last time every set hit the top '
                'of the range with plenty in reserve',
          )
        : increaseNote(kg, isWholeSet: isWholeSet),
  );

  /// Powód zwykłego skoku ciężaru, także bez asystenta.
  static String increaseNote(double kg, {required bool isWholeSet}) =>
      isWholeSet
      ? tr(
          '+${formatWeight(kg)} kg: poprzednio wszystkie serie zrobione '
              'w całości',
          '+${formatWeight(kg)} kg: last time every set was completed in full',
        )
      : tr(
          '+${formatWeight(kg)} kg: poprzednio wszystkie serie na górze '
              'zakresu',
          '+${formatWeight(kg)} kg: last time every set hit the top '
              'of the range',
        );

  /// Ten sam ciężar i cel o powtórzenie wyżej, najwyżej do [goalMax].
  /// [tooBigStepKg], gdy skok byłby za duży na ten zakres.
  factory WeightAdvice.addReps(int goalMax, {double? tooBigStepKg}) =>
      WeightAdvice._(
        AdviceKind.addReps,
        goalMax: goalMax,
        note: tooBigStepKg == null
            ? null
            : tr(
                'Zostań przy ciężarze: +${formatWeight(tooBigStepKg)} kg to za '
                    'duży skok na ten zakres',
                'Keep the weight: +${formatWeight(tooBigStepKg)} kg is too '
                    'big a jump for this range',
              ),
      );

  factory WeightAdvice.decrease(double kg) => WeightAdvice._(
    AdviceKind.decrease,
    changeKg: -kg,
    note: tr(
      '−${formatWeight(kg)} kg: dwa treningi z rzędu poniżej dolnej '
          'granicy zakresu',
      '−${formatWeight(kg)} kg: two workouts in a row below the '
          'bottom of the range',
    ),
  );

  /// Ciężar [kg] do wpisania w formularz (w ćwiczeniu z masą ciała samo
  /// obciążenie) na [reps] powtórzeń przy RIR [reserve]. Z [relief] ciężar
  /// jest już pomniejszony po przerwie, co opisuje [reliefText].
  factory WeightAdvice.load(
    double kg, {
    required int reps,
    required int reserve,
    bool isBodyweightOnly = false,
    Relief? relief,
    String? reliefText,
  }) => WeightAdvice._(
    AdviceKind.load,
    loadKg: kg,
    relief: relief,
    // Po przerwie RIR z planu nie pasuje do lżejszego ciężaru, więc go nie ma.
    note: reliefText == null
        ? tr(
            '${_loadText(kg, isBodyweightOnly)} z szacunku 1RM: $reps powt. '
                'przy RIR $reserve',
            '${_loadText(kg, isBodyweightOnly)} from your estimated '
                '1RM: ${formatReps(reps)} at RIR $reserve',
          )
        : '${_loadText(kg, isBodyweightOnly)}: $reliefText',
  );

  /// Ciężar na lżejszy tydzień albo taper ([variant]): z szacunku 1RM na RIR
  /// z planu na ten tydzień albo, bez szacunku ([reps] `null`), ciężar
  /// z ostatniego treningu.
  factory WeightAdvice.reduced(
    WorkoutVariant variant,
    double kg, {
    required int? reps,
    required int? reserve,
    bool isBodyweightOnly = false,
    Relief? relief,
    String? reliefText,
  }) {
    final title = variant.label[0].toUpperCase() + variant.label.substring(1);
    return WeightAdvice._(
      AdviceKind.load,
      loadKg: kg,
      relief: relief,
      note: [
        if (reps != null)
          tr(
            '$title: ${_loadText(kg, isBodyweightOnly)} na $reps '
                'powt.${reserve == null ? '' : ' przy RIR $reserve'}',
            '$title: ${_loadText(kg, isBodyweightOnly)} for '
                '${formatReps(reps)}${reserve == null ? '' : ' at RIR $reserve'}',
          )
        else
          tr(
            '$title: ${_loadText(kg, isBodyweightOnly)}'
                '${relief == null ? ' jak ostatnio' : ''}'
                '${reserve == null ? '' : ', RIR $reserve'}',
            '$title: '
                '${_loadText(kg, isBodyweightOnly)}${relief == null ? ' as last time' : ''}${reserve == null ? '' : ', RIR $reserve'}',
          ),
        ?reliefText,
      ].join(' · '),
    );
  }

  /// Ciężary sprzed przerwy pomniejszone o ulgę [relief] opisaną
  /// w [reliefText], zaokrąglone w dół do [stepKg]. W ćwiczeniu z masą ciała
  /// procent liczy się od masy ciała [bodyKg] z obciążeniem.
  factory WeightAdvice.comeback({
    required Relief relief,
    required String reliefText,
    required double stepKg,
    double bodyKg = 0,
  }) => WeightAdvice._(
    AdviceKind.comeback,
    reduction: relief.reduction,
    relief: relief,
    stepKg: stepKg,
    bodyKg: bodyKg,
    note: tr('$reliefText, te same powtórzenia', '$reliefText, same reps'),
  );

  /// Pierwszy trening po zakończeniu ulgi: dokładnie to, co przed przerwą.
  /// Progresja rusza dopiero od jego wyniku.
  factory WeightAdvice.fullAgain() => WeightAdvice._(
    AdviceKind.comeback,
    note: tr(
      'Koniec ulgi po przerwie: ciężary jak przed przerwą',
      'Post-break reduction is over: weights as before the break',
    ),
  );

  static String _loadText(double kg, bool isBodyweightOnly) => isBodyweightOnly
      ? tr('Masa ciała', 'Body weight')
      : '${formatWeight(kg)} kg';

  final AdviceKind kind;

  /// Zmiana względem ciężarów z poprzedniego razu.
  final double changeKg;

  /// Ciężar bezwzględny przy [AdviceKind.load].
  final double? loadKg;

  /// Górna granica zakresu przy [AdviceKind.addReps].
  final int? goalMax;

  /// Zdanie wyjaśnienia pod „Poprzednio”; `null`, gdy wystarczy cel serii.
  final String? note;

  /// Ulga po przerwie, którą ta podpowiedź już uwzględnia; `null` bez ulgi.
  final Relief? relief;

  /// Czy punktem odniesienia jest trening sprzed przerwy.
  bool get isAfterBreak => relief != null || kind == AdviceKind.comeback;

  /// Ułamek, o który zmniejsza się ciężary z poprzedniego razu.
  final double reduction;
  final double stepKg;
  final double bodyKg;

  /// Cel powtórzeń w serii, w której poprzednio było [previousReps].
  /// Po przerwie powtórzenia są jak ostatnio, co mówi już [note].
  int? repTarget(int previousReps) => switch (goalMax) {
    final max? => math.min(max, previousReps + 1),
    null => null,
  };

  /// Ciężar na dziś w serii, w której poprzednio było [previousKg].
  double weightAfter(double previousKg) {
    // Bez ulgi ciężar zostaje dokładnie taki, jaki był, także poza skokiem.
    if (reduction == 0) {
      return roundWeight(math.max(0, previousKg + changeKg));
    }
    final total = (previousKg + bodyKg) * (1 - reduction) - bodyKg;
    return roundWeight(
      math.max(0, ((total + 1e-9) / stepKg).floorToDouble() * stepKg),
    );
  }
}

/// Wynik ćwiczenia z wcześniejszego treningu, z którym porównuje się
/// dzisiejsze serie.
class PreviousPerformance {
  const PreviousPerformance({
    required this.date,
    required this.log,
    required this.isComparable,
    this.weightIncreaseKg,
    this.advice,
  });

  final DateTime date;
  final ExerciseLog log;

  /// Czy poprzednio seria miała ten sam cel, np. „8–10 powt.”. Tylko wtedy
  /// aplikacja podpowiada ciężar.
  final bool isComparable;

  /// O ile podbić dziś ciężar; `null`, gdy poprzedni wynik nie daje do tego
  /// podstaw.
  final double? weightIncreaseKg;

  /// Podpowiedź asystenta progresji; gdy jest, zastępuje [weightIncreaseKg].
  final WeightAdvice? advice;

  /// Ten sam wynik z podpowiedzią asystenta zamiast prostego skoku.
  PreviousPerformance withAdvice(WeightAdvice? advice) => PreviousPerformance(
    date: date,
    log: log,
    isComparable: isComparable,
    advice: advice,
  );

  /// Wynik serii [setIndex] (licząc od zera) dla strony [side]; `null`,
  /// gdy poprzednio tej serii nie było. Przy tym samym celu, gdy plan ma dziś
  /// więcej serii, dodatkowe porównuje się z ostatnią z poprzednich tej samej
  /// strony. Gdy strona nie ma własnych wyników, bo ćwiczenie było wcześniej
  /// na obie naraz, liczą się wszystkie.
  SetResult? resultFor(int setIndex, {Side? side}) {
    final sets = [
      for (final (index, result) in log.results.indexed)
        (number: log.setNumber(index), result: result),
    ];
    final ofSide = [
      for (final set in sets)
        if (set.result.side == side) set,
    ];
    final comparedWith = ofSide.isEmpty ? sets : ofSide;
    final number = isComparable
        ? math.min(setIndex + 1, comparedWith.last.number)
        : setIndex + 1;
    return comparedWith
        .where((set) => set.number == number)
        .firstOrNull
        ?.result;
  }

  /// Ciężar na serię [setIndex]: ciężar z szacunku 1RM albo tyle co
  /// poprzednio plus ewentualna zmiana; `null`, gdy wynik jest
  /// nieporównywalny albo był bez ciężaru.
  double? suggestedWeight(int setIndex, {Side? side}) {
    if (advice?.loadKg case final load?) return roundWeight(load);
    if (!isComparable) return null;
    final weight = resultFor(setIndex, side: side)?.weightKg;
    if (weight == null) return null;
    if (advice case final advice?) return advice.weightAfter(weight);
    return roundWeight(math.max(0, weight + (weightIncreaseKg ?? 0)));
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
    this.isReduced = false,
  });

  final DateTime date;
  final String workoutName;
  final ExerciseLog log;

  /// Wpis z celowo mniejszą pracą (lżejszy tydzień, taper, ulga po
  /// przerwie).
  final bool isReduced;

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

  /// Czy z serii można szacować 1RM. Techniki specjalistyczne mają przerwy
  /// w serii, zrzuty albo limit czasu, więc liczba powtórzeń znaczy w nich co
  /// innego niż w zwykłej serii.
  bool get countsForOneRepMax => log.exercise is! SpecialExercise;

  /// Szacowany 1RM z najlepszej serii; `null`, gdy nie ma zwykłej serii
  /// powtórzeń z ciężarem.
  double? get estimatedOneRepMaxKg {
    if (!countsForOneRepMax) return null;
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

/// Najlepsza seria każdego treningu zrobionego tą samą techniką.
typedef TechniqueProgress = ({
  SpecialExercise exercise,
  List<({DateTime date, SetResult best})> sets,
});

/// Wszystkie treningi jednego ćwiczenia, od najnowszego.
class ExerciseSummary {
  ExerciseSummary({required this.name, required List<ExerciseEntry> entries})
    : entries = List.unmodifiable(entries);

  /// Nazwa w pisowni z ostatniego treningu.
  final String name;
  final List<ExerciseEntry> entries;

  ExerciseEntry get latest => entries.first;

  /// Trening wytrzymałościowy; `null` w zwykłym ćwiczeniu. Ma własne wykresy.
  EnduranceExercise? get endurance => switch (latest.log.exercise) {
    final EnduranceExercise exercise => exercise,
    _ => null,
  };

  /// Czy jest choć jedna seria z ciężarem, czyli jest co pokazać na
  /// wykresie.
  bool get hasWeights => entries.any((entry) => entry.heaviestKg != null);

  /// Postęp w ostatnio robionej technice specjalistycznej, od najstarszego
  /// treningu: suma powtórzeń albo sekund w najlepszej serii. Liczą się tylko
  /// treningi z tym samym zapisem, np. AMRAP z tym samym czasem. `null`, gdy
  /// ćwiczenie było tylko zwykłe albo z celowo mniejszą pracą.
  TechniqueProgress? get technique {
    final full = entries.where((entry) => !entry.isReduced).toList();
    final exercise = full
        .map((entry) => entry.log.exercise)
        .whereType<SpecialExercise>()
        .firstOrNull;
    if (exercise == null) return null;
    return (
      exercise: exercise,
      sets: [
        for (final entry in full.reversed)
          if (entry.log.exercise?.hasSameGoalAs(exercise) ?? false)
            (
              date: entry.date,
              best: entry.log.results.reduce(
                (a, b) => b.value > a.value ? b : a,
              ),
            ),
      ],
    );
  }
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

  /// Ostatni wynik [exercise] z tym samym celem serii, a gdy takiego nie ma,
  /// po prostu ostatni; `null`, gdy ćwiczenia nie ma w historii.
  ///
  /// Podstawą porównania są zwykłe treningi, a w teście ([isTest])
  /// wcześniejsze testy. Lżejszy tydzień, taper i ulga po przerwie mają
  /// celowo mniejsze ciężary, więc trafiają tu dopiero, gdy nie ma niczego
  /// innego.
  PreviousPerformance? previousFor(Exercise exercise, {bool isTest = false}) {
    final key = exerciseKey(exercise.name);
    PreviousPerformance? latest;
    PreviousPerformance? latestVariant;
    for (final workout in _workouts) {
      for (final log in workout.logs) {
        if (exerciseKey(log.exerciseName) != key) continue;
        final planned = log.exercise;
        final counts = isTest
            ? workout.variant == WorkoutVariant.test
            : workout.variant == null && !log.isRelieved;
        if (counts && planned != null && planned.hasSameGoalAs(exercise)) {
          return PreviousPerformance(
            date: workout.startedAt,
            log: log,
            isComparable: true,
            weightIncreaseKg: _increase(exercise, planned, log),
          );
        }
        final other = PreviousPerformance(
          date: workout.startedAt,
          log: log,
          isComparable: false,
        );
        if (workout.variant == null && !log.isRelieved) {
          latest ??= other;
        } else {
          latestVariant ??= other;
        }
      }
    }
    return latest ?? latestVariant;
  }

  /// Wcześniejsze wykonania [exercise] z tym samym celem serii ze zwykłych
  /// treningów, od najnowszego.
  List<ExerciseLog> comparableLogs(Exercise exercise) {
    final key = exerciseKey(exercise.name);
    return [
      for (final workout in _workouts)
        if (workout.variant == null)
          for (final log in workout.logs)
            if (exerciseKey(log.exerciseName) == key && !log.isRelieved)
              if (log.exercise?.hasSameGoalAs(exercise) ?? false) log,
    ];
  }

  /// Skok ciężaru, gdy poprzednio wszystkie serie były na górnej granicy
  /// zakresu, z ciężarem i z zapasem nie mniejszym niż w planie.
  static double? _increase(
    Exercise exercise,
    Exercise planned,
    ExerciseLog log,
  ) {
    if (!exercise.tracksWeight) return null;
    if (log.results.length < planned.plannedResults) return null;
    for (final (index, result) in log.results.indexed) {
      if (result.weightKg == null || !planned.reachedTop(result)) return null;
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
            .putIfAbsent(exerciseKey(log.exerciseName), () => [])
            .add(
              ExerciseEntry(
                date: workout.startedAt,
                workoutName: workout.workoutName,
                log: log,
                bodyWeightKg: workout.bodyWeightKg,
                isReduced: workout.isReduced || log.isRelieved,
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

  /// Początek ostatniego treningu; `null`, gdy historia jest pusta.
  DateTime? get lastWorkoutAt => _workouts.firstOrNull?.startedAt;

  /// Ostatni powrót po przerwie, gdy dziś jest [today]; `null`, gdy nie było
  /// przerwy.
  Comeback? comebackAt(DateTime today) =>
      Comeback.latest(_workouts.map((workout) => workout.startedAt), today);

  /// Kiedy ostatnio ćwiczenie [name] było bez ulgi po przerwie; `null`, gdy
  /// go nie ma w historii.
  DateTime? lastFullLoadOf(String name) {
    final key = exerciseKey(name);
    for (final workout in _workouts) {
      for (final log in workout.logs) {
        if (!log.isRelieved && exerciseKey(log.exerciseName) == key) {
          return workout.startedAt;
        }
      }
    }
    return null;
  }

  /// Historia bez treningów zaczętych w chwili [moment] i później.
  TrainingHistory before(DateTime moment) => TrainingHistory(
    _workouts.where((workout) => workout.startedAt.isBefore(moment)),
  );

  /// Ostatnio wpisana masa ciała; `null`, gdy nie było jeszcze wpisu.
  double? get latestBodyWeightKg => bodyWeights.firstOrNull?.kilograms;

  /// Historia ćwiczenia o nazwie [name]; `null`, gdy go nie ma.
  ExerciseSummary? exerciseNamed(String name) {
    final key = exerciseKey(name);
    for (final summary in exercises) {
      if (exerciseKey(summary.name) == key) return summary;
    }
    return null;
  }
}
