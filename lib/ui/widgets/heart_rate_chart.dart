import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_track.dart';
import '../../domain/heart_rate_zones.dart';
import 'chart_axis.dart';
import 'time_chart.dart';

export 'time_chart.dart' show ChartBand, TimeRange;

/// Jedna linia: tętno w kolejnych sekundach od zera na osi, z
/// [HeartRateTrack.missing] tam, gdzie zegarek nic nie zmierzył.
typedef HeartRateLine = ({List<int> beats, Color color, double width});

/// Wykres tętna w czasie, z granicami stref zamiast siatki.
class HeartRateChart extends StatelessWidget {
  const HeartRateChart({
    super.key,
    required this.lines,
    required this.window,
    required this.describe,
    required this.semanticsLabel,
    this.bands = const [],
    this.zones,
    this.height = 170,
    this.selection,
    this.onSelected,
  });

  /// Linie od spodu; ostatnia jest na wierzchu.
  final List<HeartRateLine> lines;
  final TimeRange window;

  /// Tekst podpowiedzi dla chwili na osi.
  final String Function(Duration moment) describe;
  final String semanticsLabel;
  final List<ChartBand> bands;
  final HeartRateZones? zones;
  final double height;
  final TimeRange? selection;
  final ValueChanged<TimeRange?>? onSelected;

  @override
  Widget build(BuildContext context) => TimeChart(
    lines: [
      for (final (:beats, :color, :width) in lines)
        (values: beats, color: color, width: width),
    ],
    axis: HeartRateAxis(zones),
    window: window,
    describe: describe,
    semanticsLabel: semanticsLabel,
    bands: bands,
    height: height,
    selection: selection,
    onSelected: onSelected,
  );
}
