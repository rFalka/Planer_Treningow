part of 'exercise.dart';

/// Trening wytrzymałościowy na jednym sprzęcie: ciągły wysiłek albo
/// interwały z rozgrzewką i rozchodzeniem.
///
/// Cały protokół to jedna „seria” z jednym wynikiem, bo prędkość i nachylenie
/// są te same we wszystkich interwałach. Odcinki prowadzi [ProtocolRun].
class EnduranceExercise extends Exercise {
  EnduranceExercise({
    required super.name,
    required this.equipment,
    this.equipmentName = '',
    this.incline,
    required this.protocol,
    super.notes,
    super.changes,
  }) {
    if (incline case final incline? when !(incline >= 0 && incline <= 40)) {
      throw ValidationException(
        tr(
          '$name: nachylenie podaj od 0 do 40%.',
          '$name: enter an incline of 0 to 40%.',
        ),
      );
    }
  }

  final EnduranceEquipment equipment;

  /// Nazwa sprzętu spoza listy, np. „Orbitrek”.
  final String equipmentName;

  /// Nachylenie bieżni w procentach, wspólne dla całego protokołu; `null`,
  /// gdy plan go nie podaje.
  final double? incline;

  final EnduranceProtocol protocol;

  /// Sprzęt z nachyleniem, np. „Bieżnia · 18%”.
  String get equipmentLabel => [
    equipment == EnduranceEquipment.other && equipmentName.isNotEmpty
        ? equipmentName
        : equipment.label,
    if (incline case final incline?) '${formatNumber(incline)}%',
  ].join(' · ');

  /// Protokołu nie da się robić na zmianę z innym ćwiczeniem.
  @override
  bool get canBeGrouped => false;

  @override
  Measure get measure => Measure.seconds;

  @override
  String get goal => protocol.summary;

  /// Jeden protokół to nie „1 × 6 × 2 min”.
  @override
  String get prescription => goal;

  @override
  int get suggestedValue => protocol.time.inSeconds;

  @override
  int get goalMax => suggestedValue;

  /// Protokół na lżejszy tydzień i taper: około połowy odcinków albo czasu
  /// przy tej samej intensywności.
  EnduranceExercise get halved => _with(protocol: protocol.halved);

  @override
  void checkResult(SetResult result) {
    super.checkResult(result);
    if (result is! EnduranceResult) {
      throw ValidationException(
        tr(
          '$name: oczekiwano wyniku treningu wytrzymałościowego.',
          '$name: expected an endurance result.',
        ),
      );
    }
    if (result.laps.any((lap) => lap.step >= protocol.steps.length)) {
      throw ValidationException(
        tr(
          '$name: wynik ma odcinki spoza protokołu.',
          '$name: the result has intervals outside the protocol.',
        ),
      );
    }
  }

  @override
  Set<GoalPart> get goalParts => const {GoalPart.intervals};

  @override
  EnduranceExercise _changed(WeekChange change) {
    final intervals = change.intervals;
    if (intervals == null) _wrongChange();
    return _with(protocol: protocol.withMain(intervals));
  }

  /// Protokół ma zawsze jedną serię, bez RIR i superserii, więc zmieniają się
  /// tylko zmiany tygodniowe.
  @override
  EnduranceExercise copyWith({
    int? sets,
    SideSets? sideSets,
    List<int>? reserveTargets,
    Set<int>? amrapSets,
    String? Function()? group,
    List<WeekChange>? changes,
  }) => changes == null ? this : _with(changes: changes);

  EnduranceExercise _with({
    EnduranceProtocol? protocol,
    List<WeekChange>? changes,
  }) => EnduranceExercise(
    name: name,
    equipment: equipment,
    equipmentName: equipmentName,
    incline: incline,
    protocol: protocol ?? this.protocol,
    notes: notes,
    changes: changes ?? this.changes,
  );
}
