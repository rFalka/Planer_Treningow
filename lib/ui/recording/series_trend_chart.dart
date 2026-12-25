import 'package:material_ui/material_ui.dart';

import '../../domain/recording/workout_series.dart';
import '../widgets/progress_chart.dart';
import 'series_numbers.dart';

/// Wskaźnik w kolejnych treningach, z pasmem zwykłych wahań wokół kierunku
/// zmian.
class SeriesTrendChart extends StatelessWidget {
  const SeriesTrendChart(
    this.numbers, {
    super.key,
    required this.metric,
    this.height = 200,
  });

  final SeriesNumbers numbers;
  final SeriesMetric metric;
  final double height;

  @override
  Widget build(BuildContext context) {
    final points = numbers.series.pointsOf(metric);
    final trend = numbers.series.trendOf(metric);
    return ProgressChart(
      height: height,
      points: [
        for (final (:workout, :value) in points)
          (date: workout.recording.start.toLocal(), value: value),
      ],
      describe: (value) => numbers.format(metric, value),
      axisLabel: (value) => numbers.axisLabel(metric, value),
      least: numbers.leastSpanOf(metric, trend),
      ranges: trend == null
          ? null
          : [
              for (final (:workout, value: _) in points)
                (
                  low: trend.levelAt(workout) - trend.usual,
                  high: trend.levelAt(workout) + trend.usual,
                ),
            ],
      describeRange: null,
    );
  }
}
