import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_equipment.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/recording/activity.dart';
import '../../domain/recording/best_efforts.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/time_range.dart';
import '../widgets/section_card.dart';

/// Najwyższe średnie z 1, 5, 20 minut i innych czasów oraz najszybsze
/// kilometry.
class BestEffortsCard extends StatelessWidget {
  const BestEffortsCard(this.analysis, {super.key, required this.onSelected});

  final RecordingAnalysis analysis;

  /// Po dotknięciu wyniku: fragment, z którego pochodzi.
  final ValueChanged<TimeRange> onSelected;

  BestEfforts get _best => analysis.bestEfforts;
  Activity get _activity => analysis.recording.activity;

  /// Czy jest co pokazać.
  static bool fits(RecordingAnalysis analysis) =>
      analysis.bestEfforts.channels.isNotEmpty &&
      analysis.bestEfforts.times.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final channels = _best.channels;
    return SectionCard(
      title: tr('Najlepsze odcinki', 'Best efforts'),
      note: tr(
        'Dotknij wyniku, żeby zobaczyć na wykresie, kiedy był.',
        'Tap a result to see on the chart when it was.',
      ),
      children: [
        _Grid(
          header: [
            '',
            for (final channel in channels) channel.headerIn(_activity),
          ],
          rows: [
            for (final time in _best.times)
              (
                name: _labelOf(time),
                cells: [
                  for (final channel in channels)
                    switch (_best.highest(channel, time)) {
                      final best? => (
                        text: channel.plain(best.value, _activity),
                        range: best.range,
                      ),
                      null => null,
                    },
                ],
              ),
          ],
          onSelected: onSelected,
        ),
        if (_best.distances.isNotEmpty)
          _Grid(
            header: ['', tr('Czas', 'Time'), Channel.speed.headerIn(_activity)],
            rows: [
              for (final best in _best.distances)
                (
                  name: _distanceLabel(best.meters),
                  cells: [
                    (text: formatSplit(best.seconds), range: best.range),
                    (
                      text: _activity.speedUnit.plain(
                        best.meters / best.seconds,
                      ),
                      range: best.range,
                    ),
                  ],
                ),
            ],
            onSelected: onSelected,
          ),
      ],
    );
  }

  static String _labelOf(Duration time) => time.inHours > 0
      ? '${time.inHours} h'
      : time.inMinutes > 0
      ? '${time.inMinutes} min'
      : '${time.inSeconds} s';

  static String _distanceLabel(int meters) => switch (meters) {
    21097 => tr('Półmaraton', 'Half marathon'),
    42195 => tr('Maraton', 'Marathon'),
    _ => formatDistance(meters),
  };
}

typedef _Cell = ({String text, TimeRange range});

/// Tabela, w której dotyka się pojedynczego wyniku.
class _Grid extends StatelessWidget {
  const _Grid({
    required this.header,
    required this.rows,
    required this.onSelected,
  });

  final List<String> header;
  final List<({String name, List<_Cell?> cells})> rows;
  final ValueChanged<TimeRange> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final numbers = theme.textTheme.bodyLarge?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget cell(String text, TextStyle? style, {bool isFirst = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: isFirst
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.centerEnd,
            child: Text(text, style: style),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 4,
          children: [
            for (final (index, title) in header.indexed)
              Expanded(child: cell(title, small, isFirst: index == 0)),
          ],
        ),
        for (final row in rows) ...[
          const Divider(indent: 0),
          Row(
            spacing: 4,
            children: [
              Expanded(
                child: cell(
                  row.name,
                  theme.textTheme.bodyMedium,
                  isFirst: true,
                ),
              ),
              for (final value in row.cells)
                Expanded(
                  child: value == null
                      ? cell('–', numbers)
                      : Semantics(
                          button: true,
                          child: InkWell(
                            onTap: () => onSelected(value.range),
                            borderRadius: BorderRadius.circular(8),
                            child: cell(value.text, numbers),
                          ),
                        ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
