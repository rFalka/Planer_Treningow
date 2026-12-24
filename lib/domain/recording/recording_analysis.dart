import '../endurance_protocol.dart';
import '../heart_rate_analysis.dart';
import '../heart_rate_zones.dart';
import '../stair_machine.dart';
import '../time_range.dart';
import 'activity.dart';
import 'aerobic_capacity.dart';
import 'best_efforts.dart';
import 'channel.dart';
import 'efficiency.dart';
import 'elevation.dart';
import 'heart_rate_doubts.dart';
import 'power_summary.dart';
import 'movement_technique.dart';
import 'recording.dart';
import 'terrain.dart';
import 'workout_split.dart';

/// Wszystko, co da się policzyć z jednego pliku przy danym podziale na
/// odcinki. Każda część liczy się dopiero wtedy, gdy jest potrzebna.
///
/// Skąd wzięły się wzory, opisuje `docs/analiza-fit.md`.
class RecordingAnalysis {
  RecordingAnalysis({
    required this.recording,
    required this.split,
    this.zones,
    this.machine,
  });

  final Recording recording;
  final WorkoutSplit split;
  final HeartRateZones? zones;

  /// Schody z ustawień; bez nich stopień ma zwykłe 20 cm.
  final StairMachine? machine;

  double get _stepMeters => (machine ?? StairMachine.other).stepMeters;

  /// Tętno, liczone tak samo jak w treningach z aplikacji; `null` bez
  /// pomiaru.
  late final HeartRateAnalysis? heartRate = HeartRateAnalysis.of(
    split.entryFrom(recording),
    zones: zones,
  );

  /// Dlaczego tętno z tego pliku trzeba czytać ostrożnie.
  late final List<HeartRateDoubt> doubts = HeartRateDoubt.of(
    recording,
    zones: zones,
  );

  late final Elevation? elevation = Elevation.of(recording);
  late final Terrain? terrain = Terrain.of(recording, elevation);
  late final PowerSummary? power = PowerSummary.of(recording);
  late final BestEfforts bestEfforts = BestEfforts(recording);
  late final MovementTechnique? technique = MovementTechnique.of(
    recording,
    split,
  );
  late final Efficiency? efficiency = Efficiency.of(
    recording,
    split,
    stepMeters: _stepMeters,
    elevation: elevation,
  );

  late final AerobicCapacity? capacity = AerobicCapacity.of(
    recording,
    split,
    zones: zones,
    stepMeters: _stepMeters,
  );

  /// Tętno, gdy serce już dogoniło wysiłek: średnia z końcówek interwałów,
  /// a w ciągłym wysiłku z całego.
  late final double? effortBeats = () {
    final heart = heartRate;
    if (heart == null || !split.hasIntervals) return heart?.workAverage;
    final ends = heart.intervals.map((interval) => interval.atEnd).nonNulls;
    return ends.isEmpty ? null : ends.reduce((a, b) => a + b) / ends.length;
  }();

  /// [effortBeats] przeliczone na pracę [output]; `null`, gdy ta w treningu
  /// różniła się od niej tak bardzo, że wynik byłby zgadywaniem.
  ///
  /// Powyżej spoczynkowego tętno rośnie z pracą prawie po prostej, więc małą
  /// różnicę da się odliczyć.
  double? beatsAt(double output) {
    final (beats, efficiency) = (effortBeats, this.efficiency);
    if (beats == null || efficiency == null) return null;
    final share = output / efficiency.output;
    return (share - 1).abs() > Efficiency.mostDifferent
        ? null
        : HeartRateZones.usualResting +
              (beats - HeartRateZones.usualResting) * share;
  }

  /// Średnie tętno w całej części [role], np. we wszystkich przerwach;
  /// `null`, gdy jej nie było albo zegarek nic w niej nie zmierzył.
  double? beatsIn(StepRole role) => switch (_partOf(role)) {
    final ranges? => recording.averageAcross(Channel.heartRate, ranges),
    null => null,
  };

  List<TimeRange>? _partOf(StepRole role) => split
      .partsIn(recording)
      .where((part) => part.role == role)
      .firstOrNull
      ?.ranges;

  /// Ostatnia minuta rozgrzewki; `null`, gdy trwała krócej niż 3 min i tętno
  /// nie zdążyło się ustalić.
  ///
  /// Rozgrzewka robiona zawsze tak samo jest gotowym testem: przy tej samej
  /// pracy niższe tętno znaczy zwykle lepszą formę.
  late final TimeRange? warmUpEnd = switch (_partOf(StepRole.warmUp)) {
    [final range] when range.length >= const Duration(minutes: 3) => (
      from: range.to - const Duration(minutes: 1),
      to: range.to,
    ),
    _ => null,
  };

  double? techniqueIn(Channel channel, TimeRange range) =>
      MovementTechnique.valueIn(recording, channel, range);

  /// Ile metrów w górę pokonały kroki na schodach; `null` poza schodami.
  double? climbedIn(TimeRange range) {
    if (recording.activity != Activity.stairs) return null;
    final steps = recording
        .measured(Channel.cadence, range)
        .fold(0.0, (sum, cadence) => sum + cadence / 60);
    return steps == 0 ? null : steps * _stepMeters;
  }

  RecordingAnalysis withZones(HeartRateZones? zones) => RecordingAnalysis(
    recording: recording,
    split: split,
    zones: zones,
    machine: machine,
  );
}
