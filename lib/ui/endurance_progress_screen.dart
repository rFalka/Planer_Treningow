import 'package:material_ui/material_ui.dart';

import '../domain/endurance_equipment.dart';
import '../domain/endurance_progress.dart';
import '../domain/formatting.dart';
import '../domain/heart_rate_analysis.dart';
import '../domain/language.dart';
import '../domain/stair_machine.dart';
import 'formatting.dart';
import 'theme.dart';
import 'widgets/endurance_view.dart';
import 'widgets/heart_rate_summary.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/progress_chart.dart';
import 'widgets/stat_tile.dart';

/// Historia jednego protokołu na jednym sprzęcie: prędkość, moc albo poziom
/// w czasie i wszystkie treningi, od najnowszego.
class EnduranceProgressScreen extends StatelessWidget {
  const EnduranceProgressScreen({
    super.key,
    required this.series,
    this.machine,
    this.onHeartRate,
  });

  final EnduranceSeries series;

  /// Schody z ustawień, dla własnych wyników bez zapisanej maszyny.
  final StairMachine? machine;

  /// Otwiera pełną analizę tętna; bez niej widać samo średnie i maksymalne.
  final ValueChanged<EnduranceEntry>? onHeartRate;

  static Route<void> route(
    EnduranceSeries series, {
    StairMachine? machine,
    ValueChanged<EnduranceEntry>? onHeartRate,
  }) => MaterialPageRoute(
    builder: (_) => EnduranceProgressScreen(
      series: series,
      machine: machine,
      onHeartRate: onHeartRate,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final measured = series.measured;
    return Scaffold(
      appBar: LargeTitleBar(
        title: series.name,
        bottom: TitleCaption(series.equipmentLabel),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          if (series.metric case final metric? when measured.isNotEmpty) ...[
            _OutputCard(entries: measured, metric: metric),
            const SizedBox(height: 20),
          ],
          for (final entry in series.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _EntryCard(
                entry,
                machine: machine,
                onHeartRate: onHeartRate,
              ),
            ),
        ],
      ),
    );
  }
}

/// Wykres wartości ze sprzętu; w dymku punktu jest też protokół.
class _OutputCard extends StatelessWidget {
  const _OutputCard({required this.entries, required this.metric});

  /// Od najstarszego.
  final List<EnduranceEntry> entries;
  final EnduranceMetric metric;

  String get _same => switch (metric) {
    EnduranceMetric.speed => tr('ta sama prędkość', 'the same speed'),
    EnduranceMetric.level => tr('ten sam poziom', 'the same level'),
    EnduranceMetric.power => tr('ta sama moc', 'the same power'),
    EnduranceMetric.split => tr('to samo tempo', 'the same pace'),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLowerBetter = metric == EnduranceMetric.split;
    final best = entries.reduce((a, b) {
      final isBetter = isLowerBetter
          ? b.result.output! < a.result.output!
          : b.result.output! > a.result.output!;
      return isBetter ? b : a;
    });
    final latest = entries.last;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Row(
              children: [
                for (final (label, entry) in [
                  (tr('Ostatnio', 'Latest'), latest),
                  (tr('Najlepiej', 'Best'), best),
                ])
                  Expanded(
                    child: StatTile(
                      label: '$label · ${formatShortDate(entry.date)}',
                      value: metric.format(entry.result.output!),
                    ),
                  ),
              ],
            ),
            ProgressChart(
              points: [
                for (final entry in entries)
                  (date: entry.date, value: entry.result.output!),
              ],
              describe: metric.format,
              axisLabel: metric.formatPlain,
              detailOf: (index) =>
                  entries[index].exercise.protocol.shortSummary,
            ),
            Text(
              [
                tr(
                  'Dotknij punktu, żeby zobaczyć protokół: $_same przy '
                      'dłuższych odcinkach to też postęp.',
                  'Tap a point to see the protocol: $_same over longer '
                      'intervals is progress too.',
                ),
                if (isLowerBetter)
                  tr('Niżej znaczy szybciej.', 'Lower means faster.'),
              ].join(' '),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(this.entry, {this.machine, this.onHeartRate});

  final EnduranceEntry entry;
  final StairMachine? machine;
  final ValueChanged<EnduranceEntry>? onHeartRate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final analysis = HeartRateAnalysis.of(entry);
    final open = analysis == null ? null : onHeartRate;
    return Card(
      child: InkWell(
        onTap: open == null ? null : () => open(entry),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                formatDateTime(entry.date),
                style: theme.textTheme.titleMedium,
              ),
              Text(
                tr(
                  'Plan: ${entry.exercise.goal}',
                  'Plan: ${entry.exercise.goal}',
                ),
                style: muted,
              ),
              const SizedBox(height: 2),
              Text(
                keepItems(entry.result.summary),
                style: theme.textTheme.bodyLarge,
              ),
              Text(
                [
                  tr(
                    'intensywnie ${formatMinutes(entry.hardTime)}, '
                        'lekko ${formatMinutes(entry.easyTime)}',
                    'hard ${formatMinutes(entry.hardTime)}, '
                        'easy ${formatMinutes(entry.easyTime)}',
                  ),
                  if (entry.meters case final meters?) formatDistance(meters),
                  if (entry.climb(fallback: machine) case final climb?)
                    formatClimb(climb),
                ].join(' · '),
                style: muted,
              ),
              if (analysis != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(describeHeartRate(analysis), style: muted),
                    ),
                    if (open != null)
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
