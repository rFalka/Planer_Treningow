import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_equipment.dart';
import '../../domain/formatting.dart';
import '../../domain/heart_rate_analysis.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import 'grouped_card.dart';
import 'heart_rate_comparison_card.dart';
import 'interval_heart_rate_cards.dart';

/// Wskaźnik z krótkim objaśnieniem, co znaczy.
typedef Metric = ({String label, String value, String detail});

/// Wskaźniki, każdy w swoim wierszu.
class MetricsCard extends StatelessWidget {
  const MetricsCard(this.metrics, {super.key});

  final List<Metric> metrics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GroupedCard(
      children: [
        for (final metric in metrics)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(metric.label, style: theme.textTheme.titleMedium),
                      Text(
                        metric.detail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(metric.value, style: theme.textTheme.titleLarge),
              ],
            ),
          ),
      ],
    );
  }
}

/// Wskaźniki tętna z całego treningu. Są tylko te, które da się policzyć.
List<Metric> heartRateMetrics(HeartRateAnalysis analysis) {
  final result = analysis.entry.result;
  final isIntervals = analysis.intervals.length > 1;
  return [
    if (analysis.workAverage case final average?)
      (
        label: isIntervals
            ? tr('Średnio w interwałach', 'Average in the intervals')
            : tr('Średnio w wysiłku', 'Average in the work'),
        value: '${average.round()}',
        detail: tr(
          'bez rozgrzewki, przerw i rozchodzenia',
          'without the warm-up, recoveries and cooldown',
        ),
      ),
    if ((analysis.timeNearMax, analysis.zones) case (final time?, final zones?))
      (
        label: tr('Powyżej 90% maksymalnego', 'Above 90% of the maximum'),
        value: formatClock(time),
        detail: tr(
          'czyli od ${zones.nearMax} ud./min, w całym treningu',
          'that is from ${zones.nearMax} bpm, whole workout',
        ),
      ),
    if (analysis.averageDrop case final drop?)
      (
        label: tr(
          'Spadek po ${analysis.dropTime!.inSeconds} s',
          'Drop after ${analysis.dropTime!.inSeconds} s',
        ),
        value: formatDrop(drop),
        detail: isIntervals
            ? tr('średnio po interwale', 'average after an interval')
            : tr('po zakończeniu wysiłku', 'after the work ends'),
      ),
    if (analysis.drift case final drift?)
      (
        label: tr('Dryf tętna', 'Cardiac drift'),
        value: formatDrift(drift),
        detail: _describeDrift(drift),
      ),
    if (analysis.targetShares case (:final below, :final inside, :final above))
      (
        label: tr('W zaplanowanej strefie', 'In the planned zone'),
        value: _percent(inside),
        detail: tr(
          'czasu wysiłku; wyżej ${_percent(above)}, niżej ${_percent(below)}',
          'of the work time; above ${_percent(above)}, '
              'below ${_percent(below)}',
        ),
      ),
    if (analysis.perBeat case final output?)
      (
        label: tr('Na jedno uderzenie serca', 'Per heartbeat'),
        value: output.label,
        detail: _describeOutput(result.metric),
      ),
    if (analysis.trimp case final load?)
      (
        label: 'TRIMP',
        value: '${load.round()}',
        detail: tr(
          'minuty w strefach razy numer strefy',
          'minutes in the zones times the zone number',
        ),
      ),
    if (analysis.entry.effortLoad case final load?)
      (
        label: tr('RPE × minuty', 'RPE × minutes'),
        value: '${load.round()}',
        detail: 'RPE ${result.effort} × ${formatDuration(result.time)}',
      ),
  ];
}

String _percent(double share) => '${(share * 100).round()}%';

String _describeDrift(HeartRateDrift drift) {
  final from = drift.from.round();
  final to = drift.to.round();
  return drift.intervals != null
      ? tr(
          'z $from w 2. interwale do $to w ostatnim',
          'from $from in interval 2 to $to in the last one',
        )
      : tr(
          'z $from do $to między połowami wysiłku; do 5% to mało, '
              'ponad 10% dużo',
          'from $from to $to between the halves of the work; up to 5% is '
              'low, above 10% high',
        );
}

String _describeOutput(EnduranceMetric? metric) => switch (metric) {
  EnduranceMetric.power => tr(
    'praca w wysiłku; więcej znaczy wydajniej',
    'work done; more means more efficient',
  ),
  EnduranceMetric.level => tr(
    'przewyższenie w wysiłku; więcej znaczy wydajniej',
    'elevation in the work; more means more efficient',
  ),
  _ => tr(
    'droga w wysiłku; więcej znaczy wydajniej',
    'distance in the work; more means more efficient',
  ),
};
