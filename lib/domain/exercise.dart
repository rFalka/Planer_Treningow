import 'endurance_equipment.dart';
import 'endurance_protocol.dart';
import 'endurance_result.dart';
import 'errors.dart';
import 'formatting.dart';
import 'int_range.dart';
import 'language.dart';
import 'ramp_up.dart';
import 'set_result.dart';
import 'side_sets.dart';
import 'split_set_result.dart';
import 'technique/technique.dart';
import 'tempo.dart';
import 'week_change.dart';

part 'endurance_exercise.dart';
part 'special_exercise.dart';

/// Nazwa ćwiczenia do porównywania, bez względu na wielkość liter
/// i nadmiarowe spacje. Historia, testy i plan wskazują ćwiczenie nazwą,
/// więc wszędzie musi obowiązywać ta sama zasada.
String exerciseKey(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Ćwiczenie z planu treningowego.
///
/// Klasa bazowa przechowuje to, co wspólne (serie, przerwa, uwagi), a klasy
/// pochodne decydują, co jest celem serii i co się w niej mierzy. Interfejs
/// korzysta wyłącznie z tego typu, więc nowy rodzaj ćwiczenia nie wymaga
/// zmian w ekranie treningu. `sealed` sprawia, że o nowym rodzaju kompilator
/// przypomni tam, gdzie trzeba go obsłużyć: w zapisie do pliku i w kreatorze.
sealed class Exercise {
  Exercise({
    required this.name,
    int sets = 1,
    this.sideSets,
    this.rest = Duration.zero,
    this.sideRest = Duration.zero,
    this.perSide = false,
    this.startSide,
    this.tracksWeight = false,
    this.usesBodyweight = false,
    this.weightStepKg = defaultWeightStepKg,
    List<int> reserveTargets = const [],
    Set<int> amrapSets = const {},
    this.isIsolation = false,
    this.group,
    List<String> notes = const [],
    List<WeekChange> changes = const [],
  }) : sets = sideSets?.most ?? sets,
       reserveTargets = List.unmodifiable(reserveTargets),
       amrapSets = Set.unmodifiable(amrapSets),
       notes = List.unmodifiable(notes),
       changes = List.unmodifiable(
         <WeekChange>[...changes]
           ..sort((a, b) => a.fromWeek.compareTo(b.fromWeek)),
       ) {
    if (name.trim().isEmpty) {
      throw ValidationException(
        tr('Ćwiczenie musi mieć nazwę.', 'The exercise must have a name.'),
      );
    }
    if (this.sets < 1) {
      throw ValidationException(
        tr(
          '$name: potrzebna jest co najmniej 1 seria.',
          '$name: at least 1 set is needed.',
        ),
      );
    }
    if (sideSets != null && !perSide) {
      throw ValidationException(
        tr(
          '$name: różną liczbę serii na stronę podaje się tylko '
              'w ćwiczeniach wykonywanych osobno na każdą stronę.',
          '$name: a different number of sets per side only applies to '
              'exercises done separately on each side.',
        ),
      );
    }
    if (rest.isNegative || sideRest.isNegative) {
      throw ValidationException(
        tr(
          '$name: przerwa nie może być ujemna.',
          '$name: the rest cannot be negative.',
        ),
      );
    }
    if (hasSideRest && !perSide) {
      throw ValidationException(
        tr(
          '$name: przerwa między stronami dotyczy tylko ćwiczeń '
              'wykonywanych osobno na każdą stronę.',
          '$name: rest between sides only applies to exercises done '
              'separately on each side.',
        ),
      );
    }
    if (startSide != null && !perSide) {
      throw ValidationException(
        tr(
          '$name: stronę początkową podaje się tylko w ćwiczeniach '
              'wykonywanych osobno na każdą stronę.',
          '$name: a starting side can only be set for exercises done '
              'separately on each side.',
        ),
      );
    }
    if (!(weightStepKg > 0 && weightStepKg <= _maxWeightStepKg)) {
      throw ValidationException(
        tr(
          '$name: skok ciężaru musi wynosić od 0 do $_maxWeightStepKg kg.',
          '$name: the weight step must be between 0 and '
              '$_maxWeightStepKg kg.',
        ),
      );
    }
    if (reserveTargets.any((reserve) => reserve < 0)) {
      throw ValidationException(
        tr(
          '$name: RIR/SIR nie może być ujemny.',
          '$name: RIR/SIR cannot be negative.',
        ),
      );
    }
    if (reserveTargets.length > 1 && reserveTargets.length != this.sets) {
      throw ValidationException(
        tr(
          '$name: podano ${reserveTargets.length} wartości RIR/SIR '
              'na ${this.sets} serii.',
          '$name: ${reserveTargets.length} RIR/SIR values given for '
              '${this.sets} sets.',
        ),
      );
    }
    for (final position in amrapSets) {
      if (position < 0 || position >= reserveTargets.length) {
        throw ValidationException(
          tr(
            '$name: AMRAP poza listą RIR.',
            '$name: AMRAP outside the RIR list.',
          ),
        );
      }
      if (reserveTargets[position] != 0) {
        throw ValidationException(
          tr('$name: seria AMRAP ma RIR 0.', '$name: an AMRAP set has RIR 0.'),
        );
      }
    }
    for (final (index, change) in this.changes.indexed) {
      if (index > 0 && this.changes[index - 1].fromWeek == change.fromWeek) {
        throw ValidationException(
          tr(
            '$name: dwie zmiany od tego samego tygodnia.',
            '$name: two changes from the same week.',
          ),
        );
      }
      // Zgłosi błąd, gdy po zmianie zapis ćwiczenia byłby niemożliwy.
      inWeek(change.fromWeek);
    }
  }

  final String name;

  /// Liczba serii. W ćwiczeniu jednostronnym seria to obie strony, a przy
  /// różnej liczbie serii ([sideSets]) liczy się strona, która ma ich więcej.
  final int sets;

  /// Różna liczba serii na stronę; `null`, gdy obie mają tyle samo.
  final SideSets? sideSets;

  /// Liczba serii strony [side], a bez strony całego ćwiczenia.
  int setsOn(Side? side) => side == null ? sets : sideSets?.of(side) ?? sets;

  /// Serie robione na obie strony. Dalsze robi już tylko jedna.
  int get _sharedSets => sideSets?.shared ?? sets;

  /// Strona, która serię [index] (od zera) robi sama; `null`, gdy seria jest
  /// na obie strony albo ćwiczenie nie ma stron.
  Side? soloSideIn(int index) => index >= _sharedSets ? sideSets?.busier : null;

  /// Ile wyników ma całe ćwiczenie. W jednostronnym każda strona ma swój.
  int get plannedResults => sideSets?.total ?? (perSide ? sets * 2 : sets);

  /// Seria (od zera), do której należy wynik [index], też liczony od zera.
  int setOfResult(int index) => !perSide
      ? index
      : index < 2 * _sharedSets
      ? index ~/ 2
      : index - _sharedSets;

  /// Liczba pełnych serii po zapisaniu [results] wyników.
  int setsAfter(int results) => setOfResult(results);

  /// Czy po [results] wynikach brakuje drugiej strony tej samej serii.
  bool isHalfDone(int results) =>
      perSide && results.isOdd && results < 2 * _sharedSets;

  /// Przerwa po serii; zero oznacza brak zaplanowanej przerwy.
  final Duration rest;

  /// Przerwa przy zmianie strony w ćwiczeniu jednostronnym. Po drugiej
  /// stronie obowiązuje już [rest].
  final Duration sideRest;

  /// Czy cel dotyczy każdej strony ciała osobno. Wtedy każda strona ma
  /// osobny wynik.
  final bool perSide;

  /// Strona, od której zaczyna się każdą serię, np. słabsza przy różnicy
  /// między stronami; `null`, gdy wybiera użytkownik.
  final Side? startSide;

  /// Czy przy zapisie serii pytać o ciężar.
  final bool tracksWeight;

  /// Czy ćwiczący podnosi własne ciało, np. podciąganie, dipy, pompki. Wtedy
  /// zapisany ciężar to obciążenie dodatkowe, a do 1RM i wykresów dolicza
  /// się masę ciała z dnia treningu.
  final bool usesBodyweight;

  /// Najmniejszy skok ciężaru, o który aplikacja proponuje podbić ciężar,
  /// np. 1,25 kg w podciąganiu i 2,5 kg w bojach ze sztangą.
  final double weightStepKg;

  static const defaultWeightStepKg = 2.5;
  static const _maxWeightStepKg = 50;

  /// Docelowy RIR/SIR: pusta lista (brak), jedna wartość dla wszystkich serii
  /// albo osobna wartość dla każdej serii.
  final List<int> reserveTargets;

  /// Pozycje w [reserveTargets] oznaczone w planie jako AMRAP (seria do
  /// upadku, zapis „A”, np. 2-2-A). Mają RIR 0.
  final Set<int> amrapSets;

  /// Ćwiczenie izolowane, np. wznosy bokiem. Na lżejszym tygodniu się je
  /// pomija.
  final bool isIsolation;

  /// Nazwa bloku, np. superserii; `null` dla ćwiczenia samodzielnego.
  final String? group;

  /// Uwagi trenera dotyczące techniki, każda jako osobny punkt.
  final List<String> notes;

  /// Zmiany w kolejnych tygodniach bloku, od najwcześniejszej. Trening na
  /// konkretny tydzień ([inWeek]) już ich nie ma.
  final List<WeekChange> changes;

  /// Ćwiczenie w postaci na tydzień [week] bloku, licząc od 1.
  Exercise inWeek(int week) => changes.isEmpty
      ? this
      : changes
            .takeWhile((change) => change.fromWeek <= week)
            .fold(copyWith(changes: const []), _apply);

  static Exercise _apply(Exercise exercise, WeekChange change) =>
      exercise.changedBy(change);

  /// To samo ćwiczenie po zmianie [change]. Klasa pochodna bierze z niej
  /// pola, które ma, a resztę odrzuca z objaśnieniem.
  Exercise changedBy(WeekChange change);

  /// Błąd, gdy zmiana dotyczy pola, którego to ćwiczenie nie ma.
  Never _wrongChange() => throw ValidationException(
    tr(
      '$name: zmiana tygodnia nie pasuje do rodzaju ćwiczenia.',
      '$name: the weekly change does not fit this kind of exercise.',
    ),
  );

  /// Co się mierzy w serii.
  Measure get measure;

  /// Cel jednej serii bez informacji o stronach, np. „8–10 powt.”.
  String get goal;

  /// Wartość, od której zaczyna się formularz wyniku.
  int get suggestedValue;

  /// Górna granica celu serii w jednostkach [measure], np. 10 dla „8–10
  /// powt.”.
  int get goalMax;

  /// Tempo lub sposób ruchu; `null`, gdy plan go nie określa.
  String? get pace => null;

  /// Jak robi się serię, w jednym wierszu z celem, np. „tempo 20x1”; `null`,
  /// gdy plan tego nie określa.
  String? get manner => switch (pace) {
    final pace? when measure == Measure.reps => 'tempo $pace',
    final pace => pace,
  };

  /// Objaśnienia zapisu dla osoby, która go nie zna, np. fazy tempa.
  List<({String title, String text})> get explanations => const [];

  /// Nazwa techniki specjalistycznej; `null` w zwykłym ćwiczeniu.
  String? get techniqueName => null;

  /// Czas do odliczenia; `null`, gdy ćwiczenie nie jest na czas.
  Duration? get countdown => null;

  /// Serie rozgrzewkowe przed seriami roboczymi; `null`, gdy ich nie ma.
  RampUp? get rampUp => null;

  /// Pełny cel serii, np. „10 powt. na stronę”.
  String get target => perSide ? tr('$goal na stronę', '$goal per side') : goal;

  /// Serie z celem, np. „3 × 8–10 powt.” albo „P: 3, L: 2 × 8–10 powt.”.
  String get prescription => switch (sideSets) {
    final sideSets? => '$sideSets × $goal',
    null => '$sets × $target',
  };

  bool get hasRest => rest > Duration.zero;
  bool get hasSideRest => sideRest > Duration.zero;

  /// Docelowy RIR/SIR dla serii o podanym numerze, licząc od zera.
  int? reserveForSet(int index) => switch (reserveTargets.length) {
    0 => null,
    1 => reserveTargets.single,
    _ => index >= 0 && index < sets ? reserveTargets[index] : null,
  };

  /// Czy ćwiczenie nadaje się na test najwyższego ciężaru albo powtórzeń.
  bool get isTestable => measure == Measure.reps;

  /// Czy seria [result] doszła do górnej granicy celu.
  bool reachedTop(SetResult result) => result.value >= goalMax;

  /// Czy seria o numerze [index] (od zera) to AMRAP.
  bool isAmrapSet(int index) => switch (reserveTargets.length) {
    0 => false,
    1 => amrapSets.contains(0),
    _ => amrapSets.contains(index),
  };

  bool get hasAmrap => amrapSets.isNotEmpty;

  /// RIR/SIR jak w planie, np. „2-2-A”.
  String get reserveText => formatReserve(reserveTargets, amrapSets);

  /// Czy seria ma ten sam cel co w [other], np. „8–10 powt.”. Tylko wtedy
  /// wyniki obu da się uczciwie porównać. Liczba serii może być inna, bo plan
  /// zmienia ją między tygodniami.
  bool hasSameGoalAs(Exercise other) =>
      measure == other.measure && target == other.target;

  /// Kopia ze zmienioną liczbą serii, RIR, AMRAP, superserią albo zmianami
  /// tygodniowymi; [group] podaje się jako funkcję, bo `null` też jest
  /// wartością. Samo [sets] daje tyle samo serii obu stronom, a różną liczbę
  /// zachowuje dopiero [sideSets].
  Exercise copyWith({
    int? sets,
    SideSets? sideSets,
    List<int>? reserveTargets,
    Set<int>? amrapSets,
    String? Function()? group,
    List<WeekChange>? changes,
  });

  /// Różna liczba serii w kopii z [sets] i [sideSets] z [copyWith].
  SideSets? _sidesFor(int? sets, SideSets? sideSets) =>
      sideSets ?? (sets == null ? this.sideSets : null);

  /// Czy ćwiczenie może być w superserii albo bloku rozgrzewki.
  bool get canBeGrouped => true;

  /// To samo ćwiczenie w innym bloku; `null` oznacza ćwiczenie samodzielne.
  Exercise withGroup(String? group) => copyWith(group: () => group);

  /// Pilnuje, żeby do ćwiczenia nie trafił wynik innego rodzaju.
  void checkResult(SetResult result) {
    if (result.measure != measure) {
      throw ValidationException(
        tr(
          '$name: oczekiwano pola „${measure.label}”, '
              'a nie „${result.measure.label}”.',
          '$name: expected the field “${measure.label}”, not '
              '“${result.measure.label}”.',
        ),
      );
    }
    if (result.weightKg != null && !tracksWeight) {
      throw ValidationException(
        tr(
          '$name: to ćwiczenie nie zapisuje ciężaru.',
          '$name: this exercise does not record weight.',
        ),
      );
    }
    if (perSide && result.side == null) {
      throw ValidationException(
        tr('$name: wybierz stronę.', '$name: choose a side.'),
      );
    }
    if (!perSide && result.side != null) {
      throw ValidationException(
        tr(
          '$name: to ćwiczenie robi się na obie strony.',
          '$name: this exercise is done on both sides at once.',
        ),
      );
    }
  }
}

/// Jak asystent podnosi obciążenie w ćwiczeniu siłowym.
enum ProgressionMode {
  /// Podwójna progresja przy zakresie powtórzeń, ciężar do RIR przy
  /// zakresie o szerokości najwyżej 1 z podanym RIR.
  auto('Automatycznie', 'Automatic'),

  /// Najpierw powtórzenia do górnej granicy zakresu, potem ciężar.
  doubleProgression('Podwójna progresja', 'Double progression'),

  /// Ciężar wyliczony z szacunku 1RM na górną granicę zakresu przy RIR
  /// z planu.
  loadToReserve('Ciężar do RIR', 'Weight to RIR');

  const ProgressionMode(this._polish, this._english);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
}

/// Ćwiczenie siłowe: liczą się powtórzenia, zwykle w zadanym tempie.
class StrengthExercise extends Exercise {
  StrengthExercise({
    required super.name,
    required this.reps,
    this.tempo,
    this.rampUp,
    this.progression = ProgressionMode.auto,
    super.sets,
    super.sideSets,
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
    if (rampUp != null && !tracksWeight) {
      throw ValidationException(
        tr(
          '$name: serie rozgrzewkowe wymagają ćwiczenia z ciężarem.',
          '$name: warm-up sets need an exercise with weight.',
        ),
      );
    }
  }

  final IntRange reps;
  final Tempo? tempo;

  @override
  final RampUp? rampUp;

  /// Tryb asystenta wybrany w kreatorze.
  final ProgressionMode progression;

  /// Tryb, którego asystent faktycznie używa: [ProgressionMode.auto]
  /// rozstrzyga się z szerokości zakresu i RIR w planie.
  ProgressionMode get effectiveProgression => switch (progression) {
    ProgressionMode.auto =>
      reps.max - reps.min <= 1 && reserveTargets.isNotEmpty
          ? ProgressionMode.loadToReserve
          : ProgressionMode.doubleProgression,
    final chosen => chosen,
  };

  @override
  Measure get measure => Measure.reps;

  /// Jedna seria do upadku bez podanego zakresu, np. test maks. powtórzeń
  /// bez prognozy. Cel „1 powt.” wprowadzałby w błąd.
  bool get _isOpenEnded => sets == 1 && isAmrapSet(0) && reps.max == 1;

  @override
  String get goal =>
      _isOpenEnded ? tr('maks. powt.', 'max reps') : formatReps(reps);

  @override
  int get suggestedValue => reps.min;

  @override
  int get goalMax => reps.max;

  @override
  String? get pace => tempo?.toString();

  @override
  List<({String title, String text})> get explanations => [
    if (tempo case final tempo?)
      (title: 'Tempo $tempo', text: tempo.description),
  ];

  @override
  StrengthExercise changedBy(WeekChange change) {
    if (change.duration != null ||
        change.intervals != null ||
        change.technique != null) {
      _wrongChange();
    }
    return copyWith(
      sets: change.sets,
      sideSets: change.sideSets,
      reps: change.range,
      reserveTargets: change.reserveTargets,
      amrapSets: change.reserveTargets == null ? null : change.amrapSets,
    );
  }

  @override
  StrengthExercise copyWith({
    int? sets,
    SideSets? sideSets,
    IntRange? reps,
    List<int>? reserveTargets,
    Set<int>? amrapSets,
    String? Function()? group,
    List<WeekChange>? changes,
  }) => StrengthExercise(
    name: name,
    reps: reps ?? this.reps,
    tempo: tempo,
    rampUp: rampUp,
    progression: progression,
    sets: sets ?? this.sets,
    sideSets: _sidesFor(sets, sideSets),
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

/// Ćwiczenie na czas, np. plank: aplikacja odlicza zadany czas.
class TimedExercise extends Exercise {
  TimedExercise({
    required super.name,
    required this.duration,
    super.sets,
    super.sideSets,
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
    if (duration < const Duration(seconds: 1)) {
      throw ValidationException(
        tr(
          '$name: czas musi wynosić co najmniej 1 s.',
          '$name: the time must be at least 1 s.',
        ),
      );
    }
  }

  final Duration duration;

  @override
  Measure get measure => Measure.seconds;

  @override
  String get goal => formatDuration(duration);

  @override
  int get suggestedValue => duration.inSeconds;

  @override
  int get goalMax => duration.inSeconds;

  @override
  Duration? get countdown => duration;

  @override
  TimedExercise changedBy(WeekChange change) {
    if (change.range != null ||
        change.intervals != null ||
        change.technique != null) {
      _wrongChange();
    }
    return copyWith(
      sets: change.sets,
      sideSets: change.sideSets,
      duration: change.duration,
      reserveTargets: change.reserveTargets,
      amrapSets: change.reserveTargets == null ? null : change.amrapSets,
    );
  }

  @override
  TimedExercise copyWith({
    int? sets,
    SideSets? sideSets,
    Duration? duration,
    List<int>? reserveTargets,
    Set<int>? amrapSets,
    String? Function()? group,
    List<WeekChange>? changes,
  }) => TimedExercise(
    name: name,
    duration: duration ?? this.duration,
    sets: sets ?? this.sets,
    sideSets: _sidesFor(sets, sideSets),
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

/// Ćwiczenie na dystans mierzony długościami toru, np. spacer farmera.
class DistanceExercise extends Exercise {
  DistanceExercise({
    required super.name,
    required this.lengths,
    required this.lengthMeters,
    this.movement,
    super.sets,
    super.sideSets,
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
    if (lengthMeters < 1) {
      throw ValidationException(
        tr(
          '$name: tor musi mieć co najmniej 1 m.',
          '$name: the lane must be at least 1 m long.',
        ),
      );
    }
  }

  final IntRange lengths;
  final int lengthMeters;

  /// Sposób poruszania się, np. „Normal walk pace”.
  final String? movement;

  IntRange get meters =>
      IntRange(lengths.min * lengthMeters, lengths.max * lengthMeters);

  @override
  Measure get measure => Measure.lengths;

  @override
  String get goal {
    final noun = lengths.max == 1
        ? tr('długość', 'length')
        : tr('długości', 'lengths');
    return tr('$lengths $noun ($meters m)', '$lengths $noun ($meters m)');
  }

  @override
  int get suggestedValue => lengths.min;

  @override
  int get goalMax => lengths.max;

  @override
  String? get pace => movement;

  @override
  DistanceExercise changedBy(WeekChange change) {
    if (change.duration != null ||
        change.intervals != null ||
        change.technique != null) {
      _wrongChange();
    }
    return copyWith(
      sets: change.sets,
      sideSets: change.sideSets,
      lengths: change.range,
      reserveTargets: change.reserveTargets,
      amrapSets: change.reserveTargets == null ? null : change.amrapSets,
    );
  }

  @override
  DistanceExercise copyWith({
    int? sets,
    SideSets? sideSets,
    IntRange? lengths,
    List<int>? reserveTargets,
    Set<int>? amrapSets,
    String? Function()? group,
    List<WeekChange>? changes,
  }) => DistanceExercise(
    name: name,
    lengths: lengths ?? this.lengths,
    lengthMeters: lengthMeters,
    movement: movement,
    sets: sets ?? this.sets,
    sideSets: _sidesFor(sets, sideSets),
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
