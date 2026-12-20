import 'package:material_ui/material_ui.dart';

import '../domain/formatting.dart';
import '../domain/progress.dart';
import 'formatting.dart';
import 'theme.dart';
import 'widgets/completed_workout_details.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/progress_chart.dart';
import 'widgets/segmented_pills.dart';
import 'widgets/stat_tile.dart';

/// Co pokazuje wykres ćwiczenia.
enum _Metric {
  heaviest('Największy ciężar'),
  oneRepMax('Szacowany 1RM');

  const _Metric(this.label);

  final String label;

  double? of(ExerciseEntry entry) => switch (this) {
    heaviest => entry.heaviestKg,
    oneRepMax => entry.estimatedOneRepMaxKg,
  };
}

/// Historia jednego ćwiczenia: wykres i wszystkie treningi, od najnowszego.
class ExerciseProgressScreen extends StatefulWidget {
  const ExerciseProgressScreen({super.key, required this.summary});

  final ExerciseSummary summary;

  static Route<void> route(ExerciseSummary summary) => MaterialPageRoute(
    builder: (_) => ExerciseProgressScreen(summary: summary),
  );

  @override
  State<ExerciseProgressScreen> createState() => _ExerciseProgressScreenState();
}

class _ExerciseProgressScreenState extends State<ExerciseProgressScreen> {
  _Metric _metric = _Metric.heaviest;

  ExerciseSummary get _summary => widget.summary;

  @override
  Widget build(BuildContext context) {
    final entries = _summary.entries;
    final hasOneRepMax = entries.any(
      (entry) => entry.estimatedOneRepMaxKg != null,
    );
    return Scaffold(
      appBar: LargeTitleBar(title: _summary.name),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          if (_summary.hasWeights) ...[
            if (hasOneRepMax)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SegmentedPills(
                  labels: [for (final metric in _Metric.values) metric.label],
                  selected: _metric.index,
                  onSelected: (index) =>
                      setState(() => _metric = _Metric.values[index]),
                ),
              ),
            _ChartCard(entries: entries, metric: _metric),
            const SizedBox(height: 24),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              'Treningi',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          for (final entry in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _EntryCard(entry),
            ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.entries, required this.metric});

  /// Od najnowszego.
  final List<ExerciseEntry> entries;
  final _Metric metric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final points = [
      for (final entry in entries.reversed)
        if (metric.of(entry) case final value?)
          (date: entry.date, value: value),
    ];
    final best = points.reduce((a, b) => b.value > a.value ? b : a);
    // Największy ciężar jest dokładny, a szacunek podaje się do 0,1 kg.
    String describeValue(double value) => metric == _Metric.oneRepMax
        ? '${formatWeight((value * 10).round() / 10)} kg'
        : '${formatWeight(value)} kg';
    String describe(ChartPoint point) => describeValue(point.value);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Ostatnio · ${formatShortDate(points.last.date)}',
                    value: describe(points.last),
                  ),
                ),
                Expanded(
                  child: StatTile(
                    label: 'Najlepiej · ${formatShortDate(best.date)}',
                    value: describe(best),
                  ),
                ),
              ],
            ),
            ProgressChart(points: points, describe: describeValue),
            if (entries.first.usesBodyweight)
              Text(
                'Ciężar to masa ciała z dnia treningu plus obciążenie.',
                style: muted,
              ),
            if (metric == _Metric.oneRepMax)
              Text(
                'Wzór Epleya z doliczonym RIR: '
                'ciężar × (1 + (powt. + RIR) / 30), z najlepszej serii.',
                style: muted,
              ),
          ],
        ),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(this.entry);

  final ExerciseEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final planned = entry.log.exercise;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(
              '${formatShortDate(entry.date)} · ${entry.workoutName}',
              style: theme.textTheme.titleMedium,
            ),
            if (planned != null)
              Text(
                [
                  'Plan: ${planned.sets} × ${planned.target}',
                  if (entry.usesBodyweight)
                    if (entry.bodyWeightKg case final body?)
                      'masa ciała ${formatWeight(body)} kg',
                ].join(' · '),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 2),
            ExerciseLogLines(entry.log),
          ],
        ),
      ),
    );
  }
}
