import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_analysis.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import 'heart_rate_chart.dart';
import 'stat_tile.dart';

/// Tętno z jednego protokołu w skrócie: wykres, średnie i maksymalne.
///
/// Tyle widzi podopieczny. Z [onOpen] jest też przejście do pełnej analizy.
class HeartRateSummary extends StatelessWidget {
  const HeartRateSummary(this.analysis, {super.key, this.onOpen});

  final HeartRateAnalysis analysis;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        HeartRateChart(
          lines: [
            (
              beats: analysis.beatsBetween(Duration.zero, analysis.length),
              color: theme.colorScheme.tertiary,
              width: 2,
            ),
          ],
          window: (from: Duration.zero, to: analysis.length),
          bands: intervalBands(analysis),
          describe: (moment) => describeMoment(analysis, moment),
          semanticsLabel: describeHeartRate(analysis),
        ),
        Wrap(
          spacing: 28,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            StatTile(
              label: tr('Średnie tętno', 'Average heart rate'),
              value: '${analysis.average.round()}',
            ),
            StatTile(
              label: tr('Maksymalne', 'Maximum'),
              value: '${analysis.highest}',
            ),
            if (onOpen case final open?)
              TextButton.icon(
                onPressed: open,
                icon: const Icon(Icons.insights_rounded),
                label: Text(tr('Pełna analiza', 'Full analysis')),
              ),
          ],
        ),
        if (analysis.missingShare >= 0.1)
          Text(
            describeMissing(analysis),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

/// Tła interwałów z ich numerami; ciągły wysiłek nie ma numeru.
List<ChartBand> intervalBands(HeartRateAnalysis analysis) => [
  for (final interval in analysis.intervals)
    (
      from: interval.start,
      to: interval.end,
      label: analysis.intervals.length > 1 ? '${interval.number}' : '',
    ),
];

/// Podpowiedź na wykresie, np. „12:30 · 165 ud./min · Z4”.
String describeMoment(HeartRateAnalysis analysis, Duration moment) {
  final beats = analysis
      .beatsBetween(moment, moment + const Duration(seconds: 1))
      .single;
  return [
    formatClock(moment),
    if (beats == 0)
      tr('bez pomiaru', 'no reading')
    else ...[
      tr('$beats ud./min', '$beats bpm'),
      if (analysis.zones?.zoneOf(beats) case final zone? when zone > 0)
        'Z$zone',
    ],
  ].join(' · ');
}

/// Np. „tętno średnie 152, maksymalne 178”.
String describeHeartRate(HeartRateAnalysis analysis) => tr(
  'tętno średnie ${analysis.average.round()}, '
      'maksymalne ${analysis.highest}',
  'average heart rate ${analysis.average.round()}, '
      'maximum ${analysis.highest}',
);

/// Ile zegarek pominął, żeby nikt nie brał średniej za dokładną.
String describeMissing(HeartRateAnalysis analysis) {
  final percent = (analysis.missingShare * 100).round();
  return tr(
    'Zegarek nie zmierzył $percent% tego treningu, więc liczby są '
        'przybliżone.',
    'The watch missed $percent% of this workout, so the numbers are '
        'approximate.',
  );
}
