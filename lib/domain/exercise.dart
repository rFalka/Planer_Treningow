import 'errors.dart';
import 'formatting.dart';
import 'int_range.dart';
import 'ramp_up.dart';
import 'set_result.dart';
import 'tempo.dart';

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
    this.sets = 1,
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
  }) : reserveTargets = List.unmodifiable(reserveTargets),
       amrapSets = Set.unmodifiable(amrapSets),
       notes = List.unmodifiable(notes) {
    if (name.trim().isEmpty) {
      throw const ValidationException('Ćwiczenie musi mieć nazwę.');
    }
    if (sets < 1) {
      throw ValidationException('$name: potrzebna jest co najmniej 1 seria.');
    }
    if (rest.isNegative || sideRest.isNegative) {
      throw ValidationException('$name: przerwa nie może być ujemna.');
    }
    if (hasSideRest && !perSide) {
      throw ValidationException(
        '$name: przerwa między stronami dotyczy tylko ćwiczeń '
        'wykonywanych osobno na każdą stronę.',
      );
    }
    if (startSide != null && !perSide) {
      throw ValidationException(
        '$name: stronę początkową podaje się tylko w ćwiczeniach '
        'wykonywanych osobno na każdą stronę.',
      );
    }
    if (!(weightStepKg > 0 && weightStepKg <= _maxWeightStepKg)) {
      throw ValidationException(
        '$name: skok ciężaru musi wynosić od 0 do $_maxWeightStepKg kg.',
      );
    }
    if (reserveTargets.any((reserve) => reserve < 0)) {
      throw ValidationException('$name: RIR/SIR nie może być ujemny.');
    }
    if (reserveTargets.length > 1 && reserveTargets.length != sets) {
      throw ValidationException(
        '$name: podano ${reserveTargets.length} wartości RIR/SIR '
        'na $sets serii.',
      );
    }
    for (final position in amrapSets) {
      if (position < 0 || position >= reserveTargets.length) {
        throw ValidationException('$name: AMRAP poza listą RIR.');
      }
      if (reserveTargets[position] != 0) {
        throw ValidationException('$name: seria AMRAP ma RIR 0.');
      }
    }
  }

  final String name;
  final int sets;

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

  /// Objaśnienie [pace] dla osoby, która nie zna zapisu.
  String? get paceDescription => null;

  /// Czas do odliczenia; `null`, gdy ćwiczenie nie jest na czas.
  Duration? get countdown => null;

  /// Serie rozgrzewkowe przed seriami roboczymi; `null`, gdy ich nie ma.
  RampUp? get rampUp => null;

  /// Pełny cel serii, np. „10 powt. na stronę”.
  String get target => perSide ? '$goal na stronę' : goal;

  bool get hasRest => rest > Duration.zero;
  bool get hasSideRest => sideRest > Duration.zero;

  /// Docelowy RIR/SIR dla serii o podanym numerze, licząc od zera.
  int? reserveForSet(int index) => switch (reserveTargets.length) {
    0 => null,
    1 => reserveTargets.single,
    _ => index >= 0 && index < sets ? reserveTargets[index] : null,
  };

  /// Czy seria o numerze [index] (od zera) to AMRAP.
  bool isAmrapSet(int index) => switch (reserveTargets.length) {
    0 => false,
    1 => amrapSets.contains(0),
    _ => amrapSets.contains(index),
  };

  bool get hasAmrap => amrapSets.isNotEmpty;

  /// RIR/SIR jak w planie, np. „2-2-A”.
  String get reserveText => [
    for (final (position, reserve) in reserveTargets.indexed)
      amrapSets.contains(position) ? 'A' : '$reserve',
  ].join('-');

  /// Czy seria ma ten sam zapis co w [other]: ta sama liczba serii i ten sam
  /// cel. Tylko wtedy wyniki obu da się uczciwie porównać.
  bool hasSameSetsAs(Exercise other) =>
      measure == other.measure && sets == other.sets && target == other.target;

  /// Kopia ze zmienioną liczbą serii, RIR, AMRAP albo blokiem; [group]
  /// podaje się jako funkcję, bo `null` też jest wartością.
  Exercise copyWith({
    int? sets,
    List<int>? reserveTargets,
    Set<int>? amrapSets,
    String? Function()? group,
  });

  /// To samo ćwiczenie w innym bloku; `null` oznacza ćwiczenie samodzielne.
  Exercise withGroup(String? group) => copyWith(group: () => group);

  /// Pilnuje, żeby do ćwiczenia nie trafił wynik innego rodzaju.
  void checkResult(SetResult result) {
    if (result.measure != measure) {
      throw ValidationException(
        '$name: oczekiwano pola „${measure.label}”, '
        'a nie „${result.measure.label}”.',
      );
    }
    if (result.weightKg != null && !tracksWeight) {
      throw ValidationException('$name: to ćwiczenie nie zapisuje ciężaru.');
    }
    if (perSide && result.side == null) {
      throw ValidationException('$name: wybierz stronę.');
    }
    if (!perSide && result.side != null) {
      throw ValidationException('$name: to ćwiczenie robi się na obie strony.');
    }
  }
}

/// Jak asystent podnosi obciążenie w ćwiczeniu siłowym.
enum ProgressionMode {
  /// Podwójna progresja przy zakresie powtórzeń, ciężar do RIR przy
  /// zakresie o szerokości najwyżej 1 z podanym RIR.
  auto('Automatycznie'),

  /// Najpierw powtórzenia do górnej granicy zakresu, potem ciężar.
  doubleProgression('Podwójna progresja'),

  /// Ciężar wyliczony z szacunku 1RM na górną granicę zakresu przy RIR
  /// z planu.
  loadToReserve('Ciężar do RIR');

  const ProgressionMode(this.label);

  final String label;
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
  }) {
    if (rampUp != null && !tracksWeight) {
      throw ValidationException(
        '$name: serie rozgrzewkowe wymagają ćwiczenia z ciężarem.',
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
  String get goal => _isOpenEnded ? 'maks. powt.' : '$reps powt.';

  @override
  int get suggestedValue => reps.min;

  @override
  int get goalMax => reps.max;

  @override
  String? get pace => tempo?.toString();

  @override
  String? get paceDescription => tempo?.description;

  @override
  StrengthExercise copyWith({
    int? sets,
    List<int>? reserveTargets,
    Set<int>? amrapSets,
    String? Function()? group,
  }) => StrengthExercise(
    name: name,
    reps: reps,
    tempo: tempo,
    rampUp: rampUp,
    progression: progression,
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
  );
}

/// Ćwiczenie na czas, np. plank: aplikacja odlicza zadany czas.
class TimedExercise extends Exercise {
  TimedExercise({
    required super.name,
    required this.duration,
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
  }) {
    if (duration < const Duration(seconds: 1)) {
      throw ValidationException('$name: czas musi wynosić co najmniej 1 s.');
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
  TimedExercise copyWith({
    int? sets,
    List<int>? reserveTargets,
    Set<int>? amrapSets,
    String? Function()? group,
  }) => TimedExercise(
    name: name,
    duration: duration,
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
  }) {
    if (lengthMeters < 1) {
      throw ValidationException('$name: tor musi mieć co najmniej 1 m.');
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
    final noun = lengths.max == 1 ? 'długość' : 'długości';
    return '$lengths $noun ($meters m)';
  }

  @override
  int get suggestedValue => lengths.min;

  @override
  int get goalMax => lengths.max;

  @override
  String? get pace => movement;

  @override
  DistanceExercise copyWith({
    int? sets,
    List<int>? reserveTargets,
    Set<int>? amrapSets,
    String? Function()? group,
  }) => DistanceExercise(
    name: name,
    lengths: lengths,
    lengthMeters: lengthMeters,
    movement: movement,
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
  );
}
