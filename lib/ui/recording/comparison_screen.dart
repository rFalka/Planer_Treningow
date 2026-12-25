import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/recording/aligned_recordings.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/recording.dart';
import '../../domain/recording/recording_comparison.dart';
import '../../domain/time_range.dart';
import '../formatting.dart';
import '../theme.dart';
import '../widgets/comparison_table.dart';
import '../widgets/interval_heart_rate_cards.dart';
import '../widgets/large_title_bar.dart';
import '../widgets/section_card.dart';
import '../widgets/segmented_pills.dart';
import 'channel_charts_card.dart';
import 'comparison_numbers.dart';

/// Dwa pliki obok siebie: nałożone wykresy i tabela różnic.
class ComparisonScreen extends StatefulWidget {
  const ComparisonScreen({super.key, required this.comparison});

  static Route<void> route(RecordingComparison comparison) => MaterialPageRoute(
    builder: (_) => ComparisonScreen(comparison: comparison),
  );

  final RecordingComparison comparison;

  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends State<ComparisonScreen> {
  RecordingComparison get _comparison => widget.comparison;

  final _scroll = ScrollController();

  /// Czy pierwsze interwały mają zaczynać się razem.
  late bool _byIntervals = _comparison.commonIntervals > 0;
  late AlignedRecordings _aligned = _comparison.aligned(
    byIntervals: _byIntervals,
  );

  TimeRange? _selection;
  TimeRange? _window;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _align({required bool byIntervals}) => setState(() {
    _byIntervals = byIntervals;
    _aligned = _comparison.aligned(byIntervals: byIntervals);
    _selection = null;
    _window = null;
  });

  /// Zaznacza interwał z późniejszego treningu i wraca do wykresów.
  void _selectInterval(int index) {
    setState(() {
      _selection = _aligned.split.work[index];
      _window = null;
    });
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final RecordingComparison(:before, :after) = _comparison;
    final names = namesOf(_comparison);
    final activities = {
      before.recording.activity.label,
      after.recording.activity.label,
    };
    const gap = SizedBox(height: 12);
    final whole = wholeNumbers(_comparison);
    final work = workNumbers(_comparison);
    final parts = partNumbers(_comparison);
    return Scaffold(
      appBar: LargeTitleBar(
        title: tr('Porównanie', 'Comparison'),
        bottom: TitleCaption(activities.join(' · ')),
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          _Conclusion(_comparison),
          gap,
          if (_comparison.commonIntervals > 0) ...[
            SegmentedPills(
              labels: [
                tr('Od 1. interwału', 'From interval 1'),
                tr('Od startu', 'From the start'),
              ],
              selected: _byIntervals ? 0 : 1,
              onSelected: (index) => _align(byIntervals: index == 0),
            ),
            gap,
          ],
          if (_comparison.channels.isNotEmpty) ...[
            ChannelChartsCard(
              recording: _aligned.recordings.last,
              compared: _aligned.recordings.first,
              channels: _comparison.channels,
              split: _aligned.split,
              zones: after.zones,
              window: _window ?? _aligned.whole,
              selection: _selection,
              onSelected: (range) => setState(() => _selection = range),
              legend: _legend(context, names),
              children: [_actions()],
            ),
            gap,
          ],
          if (_comparison.commonIntervals > 0) ...[
            _IntervalsCard(
              _comparison,
              names: names,
              onSelected: _selectInterval,
            ),
            gap,
          ],
          if (parts.length > 1) ...[
            SectionCard(
              title: tr(
                'Tętno w częściach treningu',
                'Heart rate in the parts of the workout',
              ),
              note: parts.any((part) => part.label == warmUpEndLabel)
                  ? tr(
                      'Koniec rozgrzewki to jej ostatnia minuta. Przy takiej '
                          'samej rozgrzewce niższe tętno to zwykle lepsza '
                          'forma.',
                      'The end of the warm-up is its last minute. With the '
                          'same warm-up a lower heart rate usually means '
                          'better fitness.',
                    )
                  : null,
              children: [ComparisonTable(names: names, rows: parts)],
            ),
            gap,
          ],
          if (work.isNotEmpty) ...[
            SectionCard(
              title: after.split.hasIntervals && before.split.hasIntervals
                  ? tr('W interwałach', 'In the intervals')
                  : tr('W wysiłku', 'In the work'),
              children: [ComparisonTable(names: names, rows: work)],
            ),
            gap,
          ],
          SectionCard(
            title: tr('Cały trening', 'Whole workout'),
            children: [ComparisonTable(names: names, rows: whole)],
          ),
        ],
      ),
    );
  }

  Widget _legend(BuildContext context, ({String before, String after}) names) {
    final colors = Theme.of(context).colorScheme;
    String describe(String name, Recording recording) =>
        '$name · ${formatClock(recording.length)}';
    return Wrap(
      spacing: 18,
      runSpacing: 6,
      children: [
        ChartKey(
          color: colors.outline,
          label: describe(names.before, _comparison.before.recording),
        ),
        ChartKey(
          color: colors.tertiary,
          label: describe(names.after, _comparison.after.recording),
        ),
      ],
    );
  }

  Widget _actions() {
    final selection = _selection;
    if (selection == null && _window == null) {
      return Text(
        tr(
          'Przeciągnij w bok, żeby porównać fragment.',
          'Drag sideways to compare a part.',
        ),
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    return Wrap(
      spacing: 8,
      children: [
        if (selection != null)
          TextButton.icon(
            onPressed: () => setState(() {
              _window = selection;
              _selection = null;
            }),
            icon: const Icon(Icons.zoom_in_rounded),
            label: Text(tr('Przybliż', 'Zoom in')),
          ),
        TextButton.icon(
          onPressed: () => setState(() {
            _window = null;
            _selection = null;
          }),
          icon: const Icon(Icons.fit_screen_rounded),
          label: Text(tr('Cały wykres', 'Whole chart')),
        ),
      ],
    );
  }
}

/// Krótkie nazwy obu treningów: daty, godziny z jednego dnia albo numery,
/// gdy nie wiadomo, który był pierwszy.
({String before, String after}) namesOf(RecordingComparison comparison) {
  if (!comparison.hasOrder) {
    return (before: tr('Plik 1', 'File 1'), after: tr('Plik 2', 'File 2'));
  }
  final from = comparison.before.recording.start.toLocal();
  final to = comparison.after.recording.start.toLocal();
  final days = (before: formatShortDate(from), after: formatShortDate(to));
  return days.before == days.after
      ? (before: formatHour(from), after: formatHour(to))
      : days;
}

/// Wniosek jednym zdaniem i to, na co przy nim uważać.
class _Conclusion extends StatelessWidget {
  const _Conclusion(this.comparison);

  final RecordingComparison comparison;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text =
        describeComparison(comparison) ??
        (comparison.isSameKind
            ? tr(
                'Wspólne kanały obu treningów na jednym wykresie.',
                'The channels both workouts have, on one chart.',
              )
            : tr(
                'To różne dyscypliny, więc porównać można tylko tętno.',
                'These are different sports, so only the heart rate can be '
                    'compared.',
              ));
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(text, style: theme.textTheme.titleMedium),
            Text(
              dayToDayNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interwały jeden do jednego: tętno albo praca.
class _IntervalsCard extends StatefulWidget {
  const _IntervalsCard(
    this.comparison, {
    required this.names,
    required this.onSelected,
  });

  final RecordingComparison comparison;
  final ({String before, String after}) names;
  final ValueChanged<int> onSelected;

  @override
  State<_IntervalsCard> createState() => _IntervalsCardState();
}

class _IntervalsCardState extends State<_IntervalsCard> {
  int _view = 0;

  @override
  Widget build(BuildContext context) {
    final comparison = widget.comparison;
    final activity = comparison.after.recording.activity;
    final views = [
      for (final channel in const [
        Channel.heartRate,
        Channel.speed,
        Channel.power,
        Channel.cadence,
      ])
        if (comparison.channels.contains(channel)) channel,
    ];
    if (views.isEmpty) return const SizedBox.shrink();
    final channel = views[_view < views.length ? _view : 0];
    final (before, after) = (
      comparison.before.split.work.length,
      comparison.after.split.work.length,
    );
    return SectionCard(
      title: tr('Interwał po interwale', 'Interval by interval'),
      note: [
        if (before != after)
          tr(
            'Treningi mają $before i $after interwałów, więc porównane są '
                'pierwsze ${comparison.commonIntervals}.',
            'The workouts have $before and $after intervals, so the first '
                '${comparison.commonIntervals} are compared.',
          ),
        tapToSelect,
      ].join(' '),
      children: [
        if (views.length > 1)
          SegmentedPills(
            labels: [for (final view in views) view.labelIn(activity)],
            selected: views.indexOf(channel),
            onSelected: (index) => setState(() => _view = index),
          ),
        ComparisonTable(
          names: widget.names,
          title: channel.headerIn(activity),
          rows: intervalNumbers(comparison, channel),
          onSelected: widget.onSelected,
        ),
      ],
    );
  }
}
