import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/recording/channel.dart';
import '../formatting.dart';
import '../widgets/heart_rate_metrics.dart';
import '../widgets/time_chart.dart';
import 'channel_charts_card.dart';
import 'recording_report.dart';

/// Raport jako obraz do wysłania.
///
/// Ma zawsze tę samą szerokość i jest gęstszy niż ekrany aplikacji, bo
/// komunikatory zmniejszają wysokie obrazy i drobny tekst przestaje być
/// czytelny.
class ReportCard extends StatelessWidget {
  const ReportCard(this.report, {super.key});

  static const width = 400.0;

  final RecordingReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Container(
      width: width,
      color: colors.surfaceContainer,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 12,
            children: [
              Expanded(
                child: Text(report.title, style: theme.textTheme.headlineSmall),
              ),
              if (report.date case final date?) Text(date, style: muted),
            ],
          ),
          if (report.comment.isNotEmpty)
            Text(report.comment, style: theme.textTheme.bodyMedium),
          _Facts(report.facts),
          if (report.sections.contains(ReportSection.chart)) _Charts(report),
          if (report.average != null) _Intervals(report),
          if (report.metrics.isNotEmpty) _Metrics(report.metrics),
          if (report.zones.isNotEmpty) _Zones(report),
          Text(
            [
              if (report.author.isNotEmpty) report.author,
              'Planer Treningów',
            ].join(' · '),
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Liczby z całego treningu, po trzy w rzędzie albo wszystkie cztery.
class _Facts extends StatelessWidget {
  const _Facts(this.facts);

  final List<ReportFact> facts;

  int get _columns => facts.length == 4 ? 4 : 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      spacing: 10,
      children: [
        for (var row = 0; row < facts.length; row += _columns)
          Row(
            spacing: 10,
            children: [
              for (var index = row; index < row + _columns; index++)
                Expanded(
                  child: switch (facts.elementAtOrNull(index)) {
                    (:final label, :final value) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(value, style: theme.textTheme.titleLarge),
                        ),
                      ],
                    ),
                    null => const SizedBox.shrink(),
                  },
                ),
            ],
          ),
      ],
    );
  }
}

/// Tętno i praca pod sobą, z numerami interwałów.
class _Charts extends StatelessWidget {
  const _Charts(this.report);

  final RecordingReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final analysis = report.analysis;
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

class _Intervals extends StatelessWidget {
  const _Intervals(this.report);

  final RecordingReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final numbers = theme.textTheme.bodySmall?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final hasWork = report.workHeader != null;
    final average = report.average!;
    final hasBeats = average.average != null;
    Widget row(List<String> cells, TextStyle? style) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          for (final (index, cell) in cells.indexed)
            Expanded(
              flex: index == 0 ? 4 : 3,
              child: Text(
                cell,
                textAlign: index == 0 ? TextAlign.start : TextAlign.end,
                style: style,
              ),
            ),
        ],
      ),
    );
    List<String> cellsOf(ReportInterval interval, {String? name}) => [
      name ?? interval.name,
      interval.time,
      if (hasWork) interval.work ?? '–',
      if (hasBeats) ...[interval.average ?? '–', interval.highest ?? '–'],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row([
          ReportSection.intervals.label,
          tr('Czas', 'Time'),
          ?report.workHeader,
          if (hasBeats) ...[tr('Śr. tętno', 'Avg HR'), tr('Maks.', 'Max')],
        ], header),
        for (final interval in report.intervals) ...[
          const Divider(indent: 0),
          row(cellsOf(interval), numbers),
        ],
        const Divider(indent: 0),
        row(
          cellsOf(
            average,
            name: report.intervals.isEmpty
                ? tr(
                    'Średnio z ${report.analysis.split.work.length}',
                    'Average of ${report.analysis.split.work.length}',
                  )
                : null,
          ),
          numbers?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _Metrics extends StatelessWidget {
  const _Metrics(this.metrics);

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

class _Zones extends StatelessWidget {
  const _Zones(this.report);

  final RecordingReport report;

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
        for (final (:name, :range, :time, :share) in report.zones)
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
                  '${formatClock(time)} · ${(share * 100).round()}%',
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
