import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_zones.dart';
import '../../domain/language.dart';
import '../../domain/recording/heart_rate_overlay.dart';
import '../../domain/recording/workout_series.dart';
import 'heart_rate_overlay_chart.dart';
import 'report_blocks.dart';
import 'series_numbers.dart';
import 'series_trend_chart.dart';

/// Wniosek z jednego wskaźnika i jego wykres w kolejnych treningach.
class ReportConclusion extends StatelessWidget {
  const ReportConclusion(
    this.numbers, {
    super.key,
    required this.metric,
    required this.title,
    required this.caution,
  });

  final SeriesNumbers numbers;
  final SeriesMetric metric;
  final String title;
  final String? caution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: theme.textTheme.titleMedium),
        if (caution case final caution?)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              caution,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text(numbers.labelOf(metric), style: theme.textTheme.labelMedium),
        SeriesTrendChart(numbers, metric: metric, height: 150),
      ],
    );
  }
}

/// Tętno wszystkich treningów na jednej osi, z legendą.
class ReportOverlay extends StatelessWidget {
  const ReportOverlay(
    this.overlay, {
    super.key,
    required this.numbers,
    required this.zones,
    required this.hasLegend,
  });

  final HeartRateOverlay overlay;
  final SeriesNumbers numbers;
  final HeartRateZones? zones;
  final bool hasLegend;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 4,
    children: [
      Text(
        tr(
          'Tętno: ${overlay.name.toLowerCase()}',
          'Heart rate: ${overlay.name.toLowerCase()}',
        ),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      HeartRateOverlayChart(
        overlay,
        numbers: numbers,
        zones: zones,
        legend: hasLegend ? OverlayLegend.compact : OverlayLegend.hidden,
        height: 190,
      ),
    ],
  );
}

/// Treningi po kolei, a pod nimi ewentualne objaśnienie gwiazdki.
class ReportWorkouts extends StatelessWidget {
  const ReportWorkouts({
    super.key,
    required this.header,
    required this.rows,
    required this.footnote,
  });

  final List<String> header;
  final List<List<String>> rows;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        ReportTable(header: header, rows: rows, isStrong: (_, _) => false),
        if (footnote case final footnote?)
          Text(
            footnote,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
