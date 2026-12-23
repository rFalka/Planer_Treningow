import '../heart_rate_analysis.dart';
import '../heart_rate_zones.dart';
import '../stair_machine.dart';
import '../time_range.dart';
import 'activity.dart';
import 'best_efforts.dart';
import 'channel.dart';
import 'efficiency.dart';
import 'elevation.dart';
import 'power_summary.dart';
import 'recording.dart';
import 'movement_technique.dart';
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

  late final Elevation? elevation = Elevation.of(recording);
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
