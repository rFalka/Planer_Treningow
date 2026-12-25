import 'package:material_ui/material_ui.dart';

import '../../domain/recording/channel.dart';
import '../../domain/recording/recording_analysis.dart';
import '../widgets/heart_rate_metrics.dart';
import '../widgets/time_chart.dart';
import 'channel_charts_card.dart';
import 'recording_report.dart';

/// Tętno i praca pod sobą, z numerami interwałów.
class ReportCharts extends StatelessWidget {
  const ReportCharts(this.analysis, {super.key});

  final RecordingAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recording = analysis.recording;
    final channels = [
      if (recording.has(Channel.heartRate)) Channel.heartRate,
      ?recording.mainWork,
    ];
    final axes = {
      for (final channel in channels)
        channel: axisOf(channel, recording.activity, zones: analysis.zones),
    };
    final margins = marginsFor(axes.values);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, channel) in channels.indexed) ...[
          if (index > 0) const SizedBox(height: 10),
          Text(
            '${channel.labelIn(recording.activity)} · '
            '${describeRange(channel, recording, recording.whole)}',
            style: theme.textTheme.labelMedium,
          ),
          TimeChart(
            height: channel == Channel.heartRate ? 150 : 110,
            lines: [
              (
                values: recording.smoothedOf(
                  channel,
                  chartSmoothing(channel, recording.length),
                ),
                color: theme.colorScheme.tertiary,
                width: 1.6,
              ),
            ],
            axis: axes[channel]!,
            margins: margins,
            window: recording.whole,
            bands: splitBands(analysis.split),
            onPointed: (_) {},
            semanticsLabel: channel.labelIn(recording.activity),
          ),
        ],
      ],
    );
  }
}

/// Wskaźniki tętna z objaśnieniami, po jednym w wierszu.
class ReportMetrics extends StatelessWidget {
  const ReportMetrics(this.metrics, {super.key});

  final List<Metric> metrics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final (index, (:label, :value, :detail)) in metrics.indexed) ...[
          if (index > 0) const Divider(indent: 0),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: theme.textTheme.labelMedium),
                      Text(
                        detail,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(value, style: theme.textTheme.titleMedium),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Czas w strefach tętna jako paski.
class ReportZones extends StatelessWidget {
  const ReportZones(this.zones, {super.key});

  final List<ReportZone> zones;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final small = theme.textTheme.bodySmall?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Column(
      spacing: 4,
      children: [
        for (final (:name, :range, :clock, :share) in zones)
          Row(
            spacing: 8,
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  name,
                  style: small?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              SizedBox(
                width: 62,
                child: Text(
                  range,
                  style: small?.copyWith(color: colors.onSurfaceVariant),
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    height: 8,
                    color: colors.surfaceContainerHighest,
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: share,
                      child: Container(color: colors.tertiary),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 88,
                child: Text(
                  '$clock · ${(share * 100).round()}%',
                  textAlign: TextAlign.end,
                  style: small,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
