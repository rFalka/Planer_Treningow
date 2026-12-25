part of 'exercise.dart';

/// Ćwiczenie z zadaną sumą powtórzeń, np. 30 w najwyżej 4 seriach.
///
/// Ile zrobić w jednej serii, decyduje ćwiczący, więc ćwiczenie kończy się
/// wtedy, gdy zbierze się suma, a nie po ustalonej liczbie serii. [sets] to
/// limit, w którym trzeba się zmieścić, żeby następnym razem dostać większy
/// ciężar.
class RepTotalExercise extends Exercise {
  RepTotalExercise({
    required super.name,
    required this.total,
    this.tempo,
    this.rampUp,
    super.sets,
    super.rest,
    super.sideRest,
    super.perSide,
    super.startSide,
    super.tracksWeight,
    super.usesBodyweight,
    super.weightStepKg,
    super.reserveTargets,
    super.amrapSets,
    super.isIsolation,
    super.group,
    super.notes,
    super.changes,
  }) {
    if (total < sets || total > maxTotal) {
      throw ValidationException(
        tr(
          '$name: suma powtórzeń musi wynosić od liczby serii do $maxTotal.',
          '$name: the rep total must be between the number of sets and '
              '$maxTotal.',
        ),
      );
    }
    if (rampUp != null && !tracksWeight) {
      throw ValidationException(
        tr(
          '$name: serie rozgrzewkowe wymagają ćwiczenia z ciężarem.',
          '$name: warm-up sets need an exercise with weight.',
        ),
      );
    }
  }

  static const maxTotal = 999;

  /// Ile powtórzeń zrobić w sumie, w ćwiczeniu jednostronnym każdą stroną.
  final int total;
  final Tempo? tempo;

  @override
  final RampUp? rampUp;

  static String get title => tr('Suma powtórzeń', 'Rep total');

  static String get rules => tr(
    'Zrób w sumie tyle powtórzeń, ile podaje plan, w tylu seriach, ile '
        'potrzebujesz. Gdy zmieścisz się w limicie serii, następnym razem '
        'ciężar idzie w górę.',
    'Do the total number of reps from the plan in as many sets as you need. '
        'When you fit within the set limit, the weight goes up next time.',
  );

  @override
  String get techniqueName => title;

  @override
  List<({String title, String text})> get explanations => [
    (title: title, text: rules),
    if (tempo case final tempo?)
      (title: 'Tempo $tempo', text: tempo.description),
  ];

  @override
  Measure get measure => Measure.reps;

  /// Np. „30 powt. łącznie”.
  @override
  String get goal =>
      tr('${formatReps(total)} łącznie', '${formatReps(total)} in total');

  /// Np. „30 powt. w maks. 4 seriach”.
  @override
  String get prescription =>
      formatWithinSets(_perSideText(formatReps(total)), sets);

  @override
  String? targetFor(int index) => null;

  /// Powtórzenia jednej serii przy równym podziale sumy.
  @override
  int get suggestedValue => (total / sets).ceil();

  @override
  int get goalMax => suggestedValue;

  @override
  IntRange get loadReps => IntRange.exactly(suggestedValue);

  @override
  String? get pace => tempo?.toString();

  /// Ile powtórzeń zostało stronie [side], a bez stron całemu ćwiczeniu.
  int remaining(List<SetResult> results, {Side? side}) => math.max(
    0,
    total -
        results
            .where((result) => result.side == side)
            .fold(0, (sum, result) => sum + result.value),
  );

  /// Ile powtórzeń zaproponować na następną serię: tyle co [previous]
  /// poprzednio albo reszta podzielona na serie, które zostały do limitu, ale
  /// nie więcej, niż brakuje do sumy.
  int suggestNext(List<SetResult> results, {Side? side, int? previous}) {
    final left = remaining(results, side: side);
    final setsLeft = math.max(1, sets - setsIn(results));
    return math.min(left, previous ?? (left / setsLeft).ceil());
  }

  int _count(List<SetResult> results, Side? side) =>
      results.where((result) => result.side == side).length;

  /// Strony mogą skończyć w różnej liczbie serii. Zaczętą serię dopełnia
  /// druga strona, o ile ma jeszcze coś do zrobienia.
  @override
  Side? pendingSide(List<SetResult> results) {
    final other = perSide ? results.lastOrNull?.side?.other : null;
    return other != null &&
            _count(results, other) < _count(results, other.other) &&
            remaining(results, side: other) > 0
        ? other
        : null;
  }

  @override
  Side? soloSide(List<SetResult> results) {
    if (!perSide) return null;
    final left = [
      for (final side in Side.values)
        if (remaining(results, side: side) > 0) side,
    ];
    return left.length == 1 ? left.single : null;
  }

  @override
  int setsIn(List<SetResult> results) {
    if (!perSide) return results.length;
    final most = Side.values
        .map((side) => _count(results, side))
        .reduce(math.max);
    return pendingSide(results) == null ? most : most - 1;
  }

  @override
  bool isComplete(List<SetResult> results) => perSide
      ? Side.values.every((side) => remaining(results, side: side) == 0)
      : remaining(results) == 0;

  @override
  int expectedSets(List<SetResult> results) => isComplete(results)
      ? setsIn(results)
      : math.max(sets, setsIn(results) + 1);

  /// Np. „Seria 2 · zostało 18 z 30 powt.”.
  @override
  String describeNextSet(List<SetResult> results, {Side? side}) {
    final number = setsIn(results) + 1;
    final left = remaining(results, side: side);
    return tr(
      'Seria $number · zostało $left z $total powt.',
      'Set $number · $left of $total reps left',
    );
  }

  /// RIR z planu obowiązuje też w seriach ponad limit.
  @override
  int? reserveForSet(int index) =>
      super.reserveForSet(math.min(index, sets - 1));

  @override
  bool isAmrapSet(int index) => super.isAmrapSet(math.min(index, sets - 1));

  /// Suma zebrana w limicie serii i z RIR nie niższym niż w planie.
  @override
  bool isFullyDone(List<SetResult> results) =>
      isComplete(results) &&
      setsIn(results) <= sets &&
      results.indexed.every(
        (entry) => keepsReserve(entry.$2, results.setOf(entry.$1)),
      );

  @override
  String get progressReason => tr(
    'poprzednio cała suma w limicie serii',
    'last time the whole total fit within the set limit',
  );

  @override
  String? holdReason(List<SetResult> results) {
    if (!isComplete(results)) {
      return tr(
        'poprzednio zabrakło powtórzeń do sumy',
        'last time some reps of the total were missing',
      );
    }
    final done = setsIn(results);
    if (done > sets) {
      final count = countOf(
        done,
        tr('seria', 'set'),
        tr('serie', 'sets'),
        tr('serii', 'sets'),
      );
      return tr(
        'poprzednio $count przy limicie $sets',
        'last time $count with a limit of $sets',
      );
    }
    return tr(
      'poprzednio RIR był niższy niż w planie albo go nie podano',
      'last time the RIR was below the plan or not entered',
    );
  }

  @override
  bool hasSameGoalAs(Exercise other) =>
      other is RepTotalExercise &&
      other.total == total &&
      other.perSide == perSide;

  @override
  Set<GoalPart> get goalParts => const {GoalPart.total};

  @override
  RepTotalExercise _changed(WeekChange change) => copyWith(
    sets: change.sets,
    total: change.total ?? total,
    reserveTargets: change.reserveTargets,
    amrapSets: change.reserveTargets == null ? null : change.amrapSets,
  );

  @override
  RepTotalExercise get withHalfSet => copyWith(total: (total + 1) ~/ 2);

  /// Sama zmiana liczby serii, np. w lżejszym tygodniu, zmniejsza też sumę,
  /// żeby na serię wypadało tyle samo powtórzeń.
  @override
  RepTotalExercise copyWith({
    int? sets,
    SideSets? sideSets,
    int? total,
    List<int>? reserveTargets,
    Set<int>? amrapSets,
    String? Function()? group,
    List<WeekChange>? changes,
  }) => RepTotalExercise(
    name: name,
    total:
        total ??
        (sets == null ? this.total : (this.total * sets / this.sets).round()),
    tempo: tempo,
    rampUp: rampUp,
    sets: sets ?? this.sets,
    rest: rest,
    sideRest: sideRest,
    perSide: perSide,
    startSide: startSide,
    tracksWeight: tracksWeight,
    usesBodyweight: usesBodyweight,
    weightStepKg: weightStepKg,
    reserveTargets: reserveTargets ?? this.reserveTargets,
    amrapSets: amrapSets ?? this.amrapSets,
    isIsolation: isIsolation,
    group: group == null ? this.group : group(),
    notes: notes,
    changes: changes ?? this.changes,
  );
}
