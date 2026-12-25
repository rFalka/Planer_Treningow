import 'dart:math' as math;

import 'endurance_equipment.dart';
import 'endurance_protocol.dart';
import 'endurance_result.dart';
import 'errors.dart';
import 'formatting.dart';
import 'int_range.dart';
import 'language.dart';
import 'ramp_up.dart';
import 'set_pattern/set_pattern.dart';
import 'set_result.dart';
import 'side_sets.dart';
import 'split_set_result.dart';
import 'technique/technique.dart';
import 'tempo.dart';
import 'week_change.dart';

part 'endurance_exercise.dart';
part 'rep_total_exercise.dart';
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

  /// Ile wyników ma całe ćwiczenie. W jednostronnym każda strona ma swój.
  int get plannedResults => sideSets?.total ?? (perSide ? sets * 2 : sets);

  /// Liczba pełnych serii w [results]. W jednostronnym seria to obie strony.
  int setsIn(List<SetResult> results) {
    final count = results.length;
    if (!perSide) return count;
    return count < 2 * _sharedSets ? count ~/ 2 : count - _sharedSets;
  }

  /// Strona, której brakuje w zaczętej serii; `null`, gdy seria jest pełna
  /// albo ćwiczenie nie ma stron.
  Side? pendingSide(List<SetResult> results) =>
      perSide && results.length.isOdd && results.length < 2 * _sharedSets
      ? results.last.side?.other
      : null;

  /// Jedyna strona, która po [results] ma jeszcze serie; `null`, gdy mają je
  /// obie albo ćwiczenie nie ma stron.
  Side? soloSide(List<SetResult> results) =>
      setsIn(results) >= _sharedSets ? sideSets?.busier : null;

  /// Czy [results] to już całe ćwiczenie.
  bool isComplete(List<SetResult> results) => setsIn(results) >= sets;

  /// Ile serii będzie w sumie, gdy są już [results]. Zwykle tyle, ile w planie.
  int expectedSets(List<SetResult> results) => sets;

  /// Następna seria po [results], np. „Seria 2 z 4”; [side] to strona, której
  /// dotyczy.
  String describeNextSet(List<SetResult> results, {Side? side}) => tr(
    'Seria ${setsIn(results) + 1} z ${setsOn(side)}',
    'Set ${setsIn(results) + 1} of ${setsOn(side)}',
  );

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

  /// Czy przed pierwszą serią warto znać ciężar najcięższej, bo liczy się
  /// z niego rozgrzewka albo serie w drodze do niej.
  bool get usesTargetWeight => rampUp != null;

  /// Pełny cel serii, np. „10 powt. na stronę”.
  String get target => _perSideText(goal);

  /// Cel serii [index] (od zera). Zwykle każda ma ten sam [target]; `null`,
  /// gdy mówi o nim już [describeNextSet].
  String? targetFor(int index) => target;

  /// Wartość, od której zaczyna się formularz serii [index].
  int suggestedValueFor(int index) => suggestedValue;

  /// Powtórzenia jednej serii, na które ciężar da się policzyć z 1RM;
  /// `null`, gdy ćwiczenie nie daje takiego szacunku.
  IntRange? get loadReps => null;

  /// Czy serie liczą się do szacunku 1RM.
  bool get countsForOneRepMax => loadReps != null;

  String _perSideText(String text) =>
      perSide ? tr('$text na stronę', '$text per side') : text;

  /// Serie z celem, np. „3 × 8–10 powt.” albo „P: 3, L: 2 × 8–10 powt.”.
  String get prescription => switch (sideSets) {
    final sideSets? => '$sideSets × $goal',
    null => '$sets × $target',
  };

  /// Zapis do nagłówka ćwiczenia, pod którym widać już pojedyncze serie.
  String get headline => prescription;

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

  /// Czy przy serii [index] pytać o RIR/SIR. Zwykle tylko wtedy, gdy plan go
  /// podaje.
  bool asksReserve(int index) => reserveForSet(index) != null;

  /// Czy ćwiczenie nadaje się na test najwyższego ciężaru albo powtórzeń.
  bool get isTestable => measure == Measure.reps;

  /// Czy seria [result] doszła do górnej granicy celu.
  bool reachedTop(SetResult result) => result.value >= goalMax;

  /// Serie w drodze do najcięższej. Robi się je także wtedy, gdy ćwiczenie
  /// się skraca, tak jak serie rozgrzewkowe.
  int get setsBeforeTop => 0;

  /// Czy od serii [index] zależy, kiedy podnieść ciężar. Lżejsze serie obok
  /// najcięższej o tym nie decydują.
  bool leadsProgress(int index) => true;

  /// Ile wyników mają serie, od których zależy progresja.
  int get leadingResults => plannedResults;

  /// Czy w [results] serie, od których zależy progresja, wyszły w całości:
  /// na górnej granicy i z RIR nie niższym niż w planie.
  bool isFullyDone(List<SetResult> results) {
    var leading = 0;
    for (final (index, result) in results.indexed) {
      final set = results.setOf(index);
      if (!leadsProgress(set)) continue;
      if (!reachedTop(result) || !keepsReserve(result, set)) return false;
      leading++;
    }
    return leading >= leadingResults;
  }

  /// Czy RIR wyniku [result] serii [index] nie był niższy niż w planie.
  bool keepsReserve(SetResult result, int index) =>
      switch (reserveForSet(index)) {
        final target? => (result.reserve ?? -1) >= target,
        null => true,
      };

  /// Powód skoku ciężaru, gdy poprzednio wszystko wyszło jak trzeba.
  String get progressReason => tr(
    'poprzednio wszystkie serie na górze zakresu',
    'last time every set hit the top of the range',
  );

  /// Dlaczego po [results] ciężar zostaje, np. „poprzednio 5 serii przy
  /// limicie 4”; `null`, gdy nie trzeba tego tłumaczyć.
  String? holdReason(List<SetResult> results) => null;

  /// Czym seria [index] różni się od pozostałych, np. „back-off”; `null`,
  /// gdy niczym.
  String? setLabel(int index) => null;

  /// Skąd wziął się ciężar [kilograms] serii [index] z [loadAfter]; `null`,
  /// gdy nie trzeba tego tłumaczyć.
  String? derivedLoadNote(int index, double kilograms) => null;

  /// Ciężar serii [index], który wynika z dzisiejszych wyników [today] albo
  /// z planowanego ciężaru najcięższej serii [targetKg], np. lżejszej po top
  /// secie; `null`, gdy od nich nie zależy.
  double? loadAfter(
    List<SetResult> today,
    int index, {
    double? targetKg,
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

  /// Ćwiczenie z około połową pracy w serii. Lżejszy tydzień używa tego, gdy
  /// seria jest jedna, więc nie ma z czego ująć całych.
  Exercise get withHalfSet => this;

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
    this.pattern,
    int sets = 1,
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
  }) : super(sets: pattern?.setCount ?? sets) {
    if (rampUp != null && !tracksWeight) {
      throw ValidationException(
        tr(
          '$name: serie rozgrzewkowe wymagają ćwiczenia z ciężarem.',
          '$name: warm-up sets need an exercise with weight.',
        ),
      );
    }
    if (pattern case final pattern?) _checkPattern(pattern);
  }

  void _checkPattern(SetPattern pattern) {
    if (!tracksWeight) {
      throw ValidationException(
        tr(
          '$name: „${pattern.name}” wymaga ćwiczenia z ciężarem.',
          '$name: “${pattern.name}” needs an exercise with weight.',
        ),
      );
    }
    if (sideSets != null) {
      throw ValidationException(
        tr(
          '$name: przy „${pattern.name}” obie strony mają tyle samo serii.',
          '$name: with “${pattern.name}” both sides do the same number of '
              'sets.',
        ),
      );
    }
    if (pattern is! Pyramid) return;
    if (reserveTargets.isNotEmpty) {
      throw ValidationException(
        tr(
          '$name: w piramidzie RIR podaje się przy każdej serii.',
          '$name: in a pyramid the RIR is given with every set.',
        ),
      );
    }
    if (rampUp != null) {
      throw ValidationException(
        tr(
          '$name: w piramidzie serie w drodze do top setu zastępują '
              'rozgrzewkowe.',
          '$name: in a pyramid the sets on the way up replace the warm-up '
              'sets.',
        ),
      );
    }
  }

  final IntRange reps;
  final Tempo? tempo;

  /// Układ serii, np. piramida; `null`, gdy wszystkie serie są takie same.
  /// [reps] to wtedy powtórzenia najcięższej.
  final SetPattern? pattern;

  late final List<PlacedSet>? _layout = pattern?.layout(sets, reps);

  @override
  final RampUp? rampUp;

  /// Tryb asystenta wybrany w kreatorze.
  final ProgressionMode progression;

  /// Tryb, którego asystent faktycznie używa: [ProgressionMode.auto]
  /// rozstrzyga się z szerokości zakresu i RIR w planie.
  ProgressionMode get effectiveProgression => switch (progression) {
    ProgressionMode.auto =>
      reps.max - reps.min <= 1 && reserveForSet(setsBeforeTop) != null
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
  IntRange get loadReps => reps;

  /// Seria [index] układu. Seria spoza niego, np. z uszkodzonego wpisu, liczy
  /// się jak ostatnia.
  PlacedSet? _placed(int index) => _layout?[index.clamp(0, sets - 1)];

  /// Miejsce serii [index] (od zera) w układzie. Bez układu wszystkie są tak
  /// samo ciężkie.
  SetPlace placeOf(int index) => _placed(index)?.place ?? SetPlace.top;

  /// Zakres powtórzeń serii [index].
  IntRange repsFor(int index) => _placed(index)?.set.reps ?? reps;

  /// Jaką częścią ciężaru najcięższej serii jest ciężar serii [index].
  double shareFor(int index) => _placed(index)?.set.share ?? 1;

  /// Czy seria [index] jest taka sama jak poprzednia: na tyle samo powtórzeń
  /// i tym samym ciężarem.
  bool repeatsSet(int index) =>
      placeOf(index) == placeOf(index - 1) &&
      shareFor(index) == shareFor(index - 1) &&
      repsFor(index) == repsFor(index - 1);

  @override
  int get setsBeforeTop =>
      _layout?.where((entry) => entry.place == SetPlace.before).length ?? 0;

  @override
  bool get usesTargetWeight => super.usesTargetWeight || setsBeforeTop > 0;

  @override
  int? reserveForSet(int index) =>
      _placed(index)?.set.reserve ?? super.reserveForSet(index);

  /// W piramidzie z RIR można go wpisać także w seriach, w których plan go nie
  /// podaje.
  @override
  bool asksReserve(int index) =>
      super.asksReserve(index) ||
      (_layout?.any((entry) => entry.set.reserve != null) ?? false);

  @override
  bool isAmrapSet(int index) =>
      (_placed(index)?.set.isAmrap ?? false) || super.isAmrapSet(index);

  @override
  String get reserveText => switch (pattern?.reserveText) {
    null || '' => super.reserveText,
    final text => text,
  };

  /// Np. „1 × 3–5 powt. + 3 × 6–8 powt. −12%”.
  @override
  String get prescription => prescriptionParts.join(' + ');

  @override
  String get headline => switch (pattern?.summarize(reps)) {
    final summary? => _perSideText(summary),
    null => prescription,
  };

  @override
  List<String> get prescriptionParts => switch (pattern?.describe(sets, reps)) {
    [...final parts, final last] => [...parts, _perSideText(last)],
    _ => [super.prescription],
  };

  @override
  String targetFor(int index) => placeOf(index) == SetPlace.top
      ? target
      : _perSideText(formatReps(repsFor(index)));

  @override
  int suggestedValueFor(int index) => repsFor(index).min;

  @override
  bool leadsProgress(int index) => placeOf(index) == SetPlace.top;

  @override
  int get leadingResults => switch (_layout) {
    final layout? =>
      layout.where((entry) => entry.place == SetPlace.top).length *
          (perSide ? 2 : 1),
    null => plannedResults,
  };

  @override
  String get progressReason => pattern == null
      ? super.progressReason
      : tr(
          'poprzednio top set na górze zakresu',
          'last time the top set hit the top of the range',
        );

  @override
  String? setLabel(int index) => pattern?.labelOf(placeOf(index));

  /// Tylko przy serii lżejszej inaczej niż poprzednia: następne z tym samym
  /// procentem powtarzają jej ciężar.
  @override
  String? derivedLoadNote(int index, double kilograms) {
    if (placeOf(index) != SetPlace.after) return null;
    if (placeOf(index - 1) == SetPlace.after &&
        shareFor(index - 1) == shareFor(index)) {
      return null;
    }
    final lighter = formatPercent(1 - shareFor(index));
    return tr(
      '$lighter% lżej niż najcięższa dzisiejsza seria: '
          '${formatWeight(kilograms)} kg',
      '$lighter% lighter than today’s heaviest set: '
          '${formatWeight(kilograms)} kg',
    );
  }

  /// Serie w drodze do najcięższej liczą się z jej planowanego ciężaru,
  /// a serie po niej z tego, który naprawdę wyszedł. Gdy procent jest taki
  /// sam jak w ostatniej lżejszej, zostaje jej ciężar, także zmieniony przez
  /// ćwiczącego.
  @override
  double? loadAfter(
    List<SetResult> today,
    int index, {
    double? targetKg,
    Side? side,
    double bodyWeightKg = 0,
  }) {
    final layout = _layout;
    if (layout == null || index >= sets) return null;
    final bodyKg = usesBodyweight ? bodyWeightKg : 0.0;
    final done = [
      for (final (position, result) in today.indexed)
        if (result.side == side)
          if (result.weightKg case final kg?)
            (kg: kg, entry: _placed(today.setOf(position))!),
    ];
    final last = done.lastOrNull;
    if (last != null &&
        last.entry.place == SetPlace.after &&
        last.entry.set.share == shareFor(index)) {
      return last.kg;
    }

    /// Bez planowanego ciężaru top set wynika z serii w drodze do niego.
    double? planned() =>
        targetKg ??
        last?.entry.set.topFrom(last.kg, stepKg: weightStepKg, bodyKg: bodyKg);
    final topKg = switch (layout[index].place) {
      SetPlace.before => planned(),
      SetPlace.top when index > 0 && index == setsBeforeTop => planned(),
      SetPlace.top => null,
      SetPlace.after =>
        [
              for (final set in done)
                if (set.entry.place == SetPlace.top) set.kg,
            ].fold<double?>(null, (top, kg) => math.max(top ?? kg, kg)) ??
            targetKg,
    };
    return topKg == null
        ? null
        : layout[index].set.loadFrom(
            topKg,
            stepKg: weightStepKg,
            bodyKg: bodyKg,
          );
  }

  @override
  bool hasSameGoalAs(Exercise other) =>
      super.hasSameGoalAs(other) &&
      other is StrengthExercise &&
      switch ((pattern, other.pattern)) {
        (final own?, final others?) => own.isComparableWith(others),
        (null, null) => true,
        _ => false,
      };

  @override
  String? get techniqueName => pattern?.name;

  @override
  String? get pace => tempo?.toString();

  @override
  List<({String title, String text})> get explanations => [
    if (pattern case final pattern?) (title: pattern.name, text: pattern.rules),
    if (tempo case final tempo?)
      (title: 'Tempo $tempo', text: tempo.description),
  ];

  @override
  Set<GoalPart> get goalParts => {
    GoalPart.range,
    if (pattern != null) GoalPart.pattern,
  };

  @override
  StrengthExercise _changed(WeekChange change) {
    final next = change.pattern;
    if (next != null && next.runtimeType != pattern.runtimeType) {
      _wrongChange();
    }
    return copyWith(
      sets: change.sets,
      sideSets: change.sideSets,
      reps: change.range,
      pattern: next,
      reserveTargets: change.reserveTargets,
      amrapSets: change.reserveTargets == null ? null : change.amrapSets,
    );
  }

  @override
  StrengthExercise copyWith({
    int? sets,
    SideSets? sideSets,
    IntRange? reps,
    SetPattern? pattern,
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
    pattern:
        pattern ?? (sets == null ? this.pattern : this.pattern?.withSets(sets)),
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
