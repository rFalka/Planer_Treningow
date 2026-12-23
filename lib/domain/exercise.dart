import 'dart:math' as math;

import 'back_off.dart';
import 'endurance_equipment.dart';
import 'endurance_protocol.dart';
import 'endurance_result.dart';
import 'errors.dart';
import 'formatting.dart';
import 'int_range.dart';
import 'language.dart';
import 'ramp_up.dart';
import 'reduced_load.dart';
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

  /// To samo ćwiczenie po zmianie [change]. Klasa pochodna mówi, które części
  /// celu ma ([goalParts]) i jak je zmienić ([_changed]).
  Exercise changedBy(WeekChange change) {
    if (!goalParts.containsAll(change.goalParts)) _wrongChange();
    return _changed(change);
  }

  /// Części celu, które można zmieniać co tydzień.
  Set<GoalPart> get goalParts;

  Exercise _changed(WeekChange change);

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
  String get target => _perSideText(goal);

  /// Cel serii [index] (od zera). Zwykle każda ma ten sam [target].
  String targetFor(int index) => target;

  /// Wartość, od której zaczyna się formularz serii [index].
  int suggestedValueFor(int index) => suggestedValue;

  String _perSideText(String text) =>
      perSide ? tr('$text na stronę', '$text per side') : text;

  /// Serie z celem, np. „3 × 8–10 powt.” albo „P: 3, L: 2 × 8–10 powt.”.
  String get prescription => switch (sideSets) {
    final sideSets? => '$sideSets × $goal',
    null => '$sets × $target',
  };

  /// [prescription] w częściach, które najlepiej pokazać w osobnych
  /// wierszach, np. serie ciężkie i lżejsze.
  List<String> get prescriptionParts => [prescription];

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

  /// Czy od serii [index] zależy, kiedy podnieść ciężar. Lżejsze serie po
  /// najcięższej o tym nie decydują.
  bool leadsProgress(int index) => true;

  /// Ile wyników mają serie, od których zależy progresja.
  int get leadingResults => plannedResults;

  /// Powód skoku ciężaru, gdy poprzednio wszystko wyszło jak trzeba.
  String get progressReason => tr(
    'poprzednio wszystkie serie na górze zakresu',
    'last time every set hit the top of the range',
  );

  /// Czym seria [index] różni się od pozostałych, np. „back-off”; `null`,
  /// gdy niczym.
  String? setLabel(int index) => null;

  /// Skąd wziął się ciężar [kilograms] serii [index] z [loadAfter]; `null`,
  /// gdy nie trzeba tego tłumaczyć.
  String? derivedLoadNote(int index, double kilograms) => null;

  /// Ciężar serii [index], który wynika z dzisiejszych wyników [today], np.
  /// lżejszej po najcięższej; `null`, gdy od nich nie zależy.
  double? loadAfter(
    List<SetResult> today,
    int index, {
    Side? side,
    double bodyWeightKg = 0,
  }) => null;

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
    this.backOff,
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
    if (backOff != null && !tracksWeight) {
      throw ValidationException(
        tr(
          '$name: lżejsze serie wymagają ćwiczenia z ciężarem.',
          '$name: back-off sets need an exercise with weight.',
        ),
      );
    }
    if (backOff != null && sideSets != null) {
      throw ValidationException(
        tr(
          '$name: przy lżejszych seriach obie strony mają ich tyle samo.',
          '$name: with back-off sets both sides do the same number of sets.',
        ),
      );
    }
  }

  final IntRange reps;
  final Tempo? tempo;

  /// Lżejsze serie po ciężkich; `null`, gdy wszystkie serie są takie same.
  final BackOff? backOff;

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

  /// Ile pierwszych serii jest ciężkich. Gdy serii ubywa, np. w lżejszym
  /// tygodniu, co najmniej jedna zostaje lżejsza, o ile są dwie.
  int get topSets => switch (backOff) {
    final backOff? => math.min(backOff.topSets, math.max(1, sets - 1)),
    null => sets,
  };

  /// Czy seria [index] (od zera) jest już tą lżejszą.
  bool isBackOffSet(int index) => backOff != null && index >= topSets;

  /// Zakres powtórzeń serii [index].
  IntRange repsFor(int index) => isBackOffSet(index) ? backOff!.reps : reps;

  /// Np. „1 × 3–5 powt. + 3 × 6–8 powt. −12%”.
  @override
  String get prescription => prescriptionParts.join(' + ');

  @override
  List<String> get prescriptionParts => switch (backOff) {
    final backOff? when topSets < sets => [
      '$topSets × $goal',
      _perSideText('${sets - topSets} × ${backOff.goal}'),
    ],
    _ => [super.prescription],
  };

  @override
  String targetFor(int index) =>
      isBackOffSet(index) ? _perSideText(formatReps(backOff!.reps)) : target;

  @override
  int suggestedValueFor(int index) => repsFor(index).min;

  @override
  bool leadsProgress(int index) => !isBackOffSet(index);

  @override
  int get leadingResults =>
      backOff == null ? plannedResults : topSets * (perSide ? 2 : 1);

  @override
  String get progressReason => backOff == null
      ? super.progressReason
      : tr(
          'poprzednio top set na górze zakresu',
          'last time the top set hit the top of the range',
        );

  @override
  String? setLabel(int index) => backOff == null
      ? null
      : isBackOffSet(index)
      ? 'back-off'
      : 'top set';

  /// Tylko przy pierwszej lżejszej serii: następne powtarzają jej ciężar.
  @override
  String? derivedLoadNote(int index, double kilograms) => switch (backOff) {
    final backOff? when index == topSets => tr(
      '${formatPercent(backOff.reduction)}% lżej niż najcięższa dzisiejsza '
          'seria: ${formatWeight(kilograms)} kg',
      '${formatPercent(backOff.reduction)}% lighter than today’s heaviest '
          'set: ${formatWeight(kilograms)} kg',
    ),
    _ => null,
  };

  /// Pierwsza lżejsza seria liczy się z najcięższej tego dnia, a następne
  /// idą za nią, żeby zmiana wpisana przez ćwiczącego została.
  @override
  double? loadAfter(
    List<SetResult> today,
    int index, {
    Side? side,
    double bodyWeightKg = 0,
  }) {
    if (!isBackOffSet(index)) return null;
    final weights = [
      for (final (position, result) in today.indexed)
        if (result.side == side)
          if (result.weightKg case final kg?)
            (kg: kg, isLighter: isBackOffSet(setOfResult(position))),
    ];
    if (weights.isEmpty) return null;
    if (weights.last.isLighter) return weights.last.kg;
    return reducedLoad(
      weights.map((set) => set.kg).reduce(math.max),
      backOff!.reduction,
      stepKg: weightStepKg,
      bodyKg: usesBodyweight ? bodyWeightKg : 0,
    );
  }

  /// Z lżejszymi seriami porównuje się tylko takie samo ćwiczenie. O ile są
  /// lżejsze, nie ma znaczenia, bo ich ciężar i tak wynika z najcięższej.
  @override
  bool hasSameGoalAs(Exercise other) =>
      super.hasSameGoalAs(other) &&
      other is StrengthExercise &&
      other.backOff?.reps == backOff?.reps;

  @override
  String? get techniqueName => backOff == null ? null : BackOff.name;

  @override
  String? get pace => tempo?.toString();

  @override
  List<({String title, String text})> get explanations => [
    if (backOff != null) (title: BackOff.name, text: BackOff.rules),
    if (tempo case final tempo?)
      (title: 'Tempo $tempo', text: tempo.description),
  ];

  @override
  Set<GoalPart> get goalParts => {
    GoalPart.range,
    if (backOff != null) GoalPart.backOff,
  };

  @override
  StrengthExercise _changed(WeekChange change) => copyWith(
    sets: change.sets,
    sideSets: change.sideSets,
    reps: change.range,
    backOff: change.backOff,
    reserveTargets: change.reserveTargets,
    amrapSets: change.reserveTargets == null ? null : change.amrapSets,
  );

  @override
  StrengthExercise copyWith({
    int? sets,
    SideSets? sideSets,
    IntRange? reps,
    BackOff? backOff,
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
    backOff: backOff ?? this.backOff,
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
  Set<GoalPart> get goalParts => const {GoalPart.duration};

  @override
  TimedExercise _changed(WeekChange change) => copyWith(
    sets: change.sets,
    sideSets: change.sideSets,
    duration: change.duration,
    reserveTargets: change.reserveTargets,
    amrapSets: change.reserveTargets == null ? null : change.amrapSets,
  );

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
  Set<GoalPart> get goalParts => const {GoalPart.range};

  @override
  DistanceExercise _changed(WeekChange change) => copyWith(
    sets: change.sets,
    sideSets: change.sideSets,
    lengths: change.range,
    reserveTargets: change.reserveTargets,
    amrapSets: change.reserveTargets == null ? null : change.amrapSets,
  );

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
