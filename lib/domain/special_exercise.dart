part of 'exercise.dart';

/// Ćwiczenie robione techniką specjalistyczną, np. klastrem albo drop setem.
///
/// Serie, długie przerwy, strony i ciężar są takie jak w każdym ćwiczeniu.
/// Z czego składa się seria i co się w niej zapisuje, mówi [technique], więc
/// plan, historia i przebieg treningu nie muszą znać poszczególnych technik.
class SpecialExercise extends Exercise {
  SpecialExercise({
    required super.name,
    required this.technique,
    this.rampUp,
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
    super.isIsolation,
    super.group,
    super.notes,
    super.changes,
  }) {
    if (reserveTargets.isNotEmpty && !technique.hasReserve) {
      throw ValidationException(
        tr(
          '$name: technika „${technique.name}” nie ma RIR.',
          '$name: the “${technique.name}” technique has no RIR.',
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
    if (group != null && !canBeGrouped) {
      throw ValidationException(
        tr(
          '$name: „${technique.name}” nie może być w superserii.',
          '$name: “${technique.name}” cannot be in a superset.',
        ),
      );
    }
  }

  final Technique technique;

  @override
  final RampUp? rampUp;

  @override
  Measure get measure => technique.measure;

  @override
  String get goal => technique.goal;

  @override
  String get prescription => technique.isWholeTask && sets == 1 && !perSide
      ? goal
      : super.prescription;

  @override
  int get suggestedValue =>
      technique.plannedParts.fold(0, (sum, value) => sum + value);

  @override
  int get goalMax => suggestedValue;

  @override
  Duration? get countdown => technique.countdown;

  @override
  String get techniqueName => technique.name;

  @override
  String? get manner => technique.detail;

  @override
  List<({String title, String text})> get explanations => [
    (title: technique.name, text: technique.rules),
  ];

  @override
  bool get canBeGrouped => technique.canBeGrouped;

  @override
  SpecialExercise get withHalfSet => copyWith(technique: technique.halved);

  @override
  bool reachedTop(SetResult result) => technique.isFull(result);

  @override
  String get progressReason => tr(
    'poprzednio wszystkie serie zrobione w całości',
    'last time every set was completed in full',
  );

  /// Porównuje się tylko serie zrobione dokładnie tą samą techniką: inna
  /// przerwa albo inny czas to inny wysiłek.
  @override
  bool hasSameGoalAs(Exercise other) =>
      other is SpecialExercise &&
      other.technique == technique &&
      other.perSide == perSide;

  @override
  void checkResult(SetResult result) {
    super.checkResult(result);
    if (technique.plannedParts.isNotEmpty && result is! SplitSetResult) {
      throw ValidationException(
        tr(
          '$name: oczekiwano serii zapisanej w częściach.',
          '$name: expected a set recorded in parts.',
        ),
      );
    }
  }

  @override
  Set<GoalPart> get goalParts => const {GoalPart.technique};

  @override
  SpecialExercise _changed(WeekChange change) {
    final next = change.technique;
    if (next != null && next.runtimeType != technique.runtimeType) {
      _wrongChange();
    }
    return copyWith(
      sets: change.sets,
      sideSets: change.sideSets,
      technique: next,
      reserveTargets: change.reserveTargets,
    );
  }

  /// Techniki nie mają serii AMRAP, więc [amrapSets] nic nie zmienia.
  @override
  SpecialExercise copyWith({
    int? sets,
    SideSets? sideSets,
    Technique? technique,
    List<int>? reserveTargets,
    Set<int>? amrapSets,
    String? Function()? group,
    List<WeekChange>? changes,
  }) => SpecialExercise(
    name: name,
    technique: technique ?? this.technique,
    rampUp: rampUp,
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
    isIsolation: isIsolation,
    group: group == null ? this.group : group(),
    notes: notes,
    changes: changes ?? this.changes,
  );
}
