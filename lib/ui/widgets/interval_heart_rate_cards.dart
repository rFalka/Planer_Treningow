import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_analysis.dart';
import '../../domain/heart_rate_track.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import 'heart_rate_chart.dart';
import 'heart_rate_columns.dart';
import 'section_card.dart';
import 'segmented_pills.dart';

/// Tabela z interwałami: numer i kilka liczb w każdym wierszu.
class IntervalTable extends StatefulWidget {
  const IntervalTable({
    super.key,
    required this.header,
    required this.rows,
    this.onSelected,
    this.isNumberWide = false,
    this.summary,
  });

  /// Podpisy kolumn; pierwsza to numer interwału.
  final List<String> header;
  final List<List<String>> rows;

  /// Dostaje numer dotkniętego wiersza, od zera; `null`, gdy nie ma czego
  /// zaznaczać.
  final ValueChanged<int>? onSelected;

  /// Czy obok numeru jest jeszcze długość interwału.
  final bool isNumberWide;

  /// Ostatni wiersz, np. ze średnimi.
  final List<String>? summary;

  @override
  State<IntervalTable> createState() => _IntervalTableState();
}

class _IntervalTableState extends State<IntervalTable> {
  bool _showsAll = false;

  /// Więcej wierszy schowałoby wszystko, co jest pod tabelą.
  static const _firstRows = 10;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final numbers = theme.textTheme.bodyLarge?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final rows = widget.rows;
    final isLong = rows.length > _firstRows + 2 && !_showsAll;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _row(
          widget.header,
          theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        for (final (index, cells)
            in rows.take(isLong ? _firstRows : rows.length).indexed) ...[
          const Divider(indent: 0),
          if (widget.onSelected case final onSelected?)
            Semantics(
              button: true,
              child: InkWell(
                onTap: () => onSelected(index),
                borderRadius: BorderRadius.circular(8),
                child: _row(cells, numbers),
              ),
            )
          else
            _row(cells, numbers),
        ],
        if (widget.summary case final summary?) ...[
          const Divider(indent: 0),
          _row(summary, numbers?.copyWith(fontWeight: FontWeight.w600)),
        ],
        if (isLong)
          TextButton(
            onPressed: () => setState(() => _showsAll = true),
            child: Text(
              tr(
                'Pokaż wszystkie (${rows.length})',
                'Show all (${rows.length})',
              ),
            ),
          ),
      ],
    );
  }

  Widget _row(List<String> cells, TextStyle? style) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      spacing: 4,
      children: [
        for (final (index, cell) in cells.indexed)
          Expanded(
            // Numer jest wąski, a nazwa albo długość interwału potrzebuje
            // więcej miejsca niż liczby.
            flex: index > 0 ? 4 : (widget.isNumberWide ? 7 : 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: index == 0
                  ? AlignmentDirectional.centerStart
                  : AlignmentDirectional.centerEnd,
              child: Text(cell, style: style),
            ),
          ),
      ],
    ),
  );
}

/// Tętno w kolejnych interwałach, wiersz po wierszu: w samym wysiłku albo
/// w przerwie po nim.
class IntervalTableCard extends StatefulWidget {
  const IntervalTableCard(this.analysis, {super.key, required this.onSelected});

  final HeartRateAnalysis analysis;

  /// Po dotknięciu wiersza.
  final ValueChanged<IntervalHeartRate> onSelected;

  @override
  State<IntervalTableCard> createState() => _IntervalTableCardState();
}

class _IntervalTableCardState extends State<IntervalTableCard> {
  int _view = 0;

  @override
  Widget build(BuildContext context) {
    final views = [
      HeartRateColumns.effort(widget.analysis),
      HeartRateColumns.recovery(widget.analysis),
    ].where((view) => !view.isEmpty).toList();
    final view = views[_view < views.length ? _view : 0];
    final intervals = widget.analysis.intervals;
    final isPyramid = intervals.any(
      (interval) => interval.plannedLength != intervals.first.plannedLength,
    );
    return SectionCard(
      title: tr('Interwały', 'Intervals'),
      note: [...view.notes, tapToSelect].join(' '),
      children: [
        if (views.length > 1)
          SegmentedPills(
            labels: [for (final view in views) view.name],
            selected: views.indexOf(view),
            onSelected: (index) => setState(() => _view = index),
          ),
        IntervalTable(
          header: ['', ...view.header],
          rows: [
            for (final interval in intervals)
              [
                isPyramid
                    ? '${interval.number} · ${interval.plannedLength}'
                    : '${interval.number}',
                ...view.cellsOf(interval),
              ],
          ],
          isNumberWide: isPyramid,
          onSelected: (index) => widget.onSelected(intervals[index]),
        ),
      ],
    );
  }
}

/// Podpowiedź pod tabelą interwałów.
String get tapToSelect => tr(
  'Dotknij wiersza, żeby zaznaczyć interwał na wykresie.',
  'Tap a row to select the interval on the chart.',
);

/// Interwały nałożone na siebie od wspólnego początku: widać, jak zmienia się
/// narastanie tętna i spadek w przerwie.
class IntervalOverlayCard extends StatelessWidget {
  const IntervalOverlayCard(this.analysis, {super.key});

  final HeartRateAnalysis analysis;

  /// Przy większej liczbie linie zlewają się w plamę.
  static const _maxLines = 6;

  /// Kilka interwałów w równych odstępach, zawsze z pierwszym i ostatnim.
  List<IntervalHeartRate> get _shown {
    final all = analysis.intervals;
    if (all.length <= _maxLines) return all;
    return [
      for (var index = 0; index < _maxLines; index++)
        all[(index * (all.length - 1) / (_maxLines - 1)).round()],
    ];
  }

  static Duration _lengthOf(IntervalHeartRate interval) =>
      interval.duration + (interval.recovery ?? Duration.zero);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final shown = _shown;
    final end = shown.map(_lengthOf).reduce((a, b) => a > b ? a : b);
    final work = shown
        .map((interval) => interval.duration)
        .reduce((a, b) => a < b ? a : b);
    // Od jasnego do ciemnego, bo interwały mają swoją kolejność.
    Color colorOf(int index) => Color.alphaBlend(
      colors.tertiary.withValues(
        alpha: 0.3 + 0.7 * index / math.max(1, shown.length - 1),
      ),
      colors.surfaceContainer,
    );
    final lines = [
      for (final (index, interval) in shown.indexed)
        (
          beats: analysis.beatsBetween(
            interval.start,
            interval.start + _lengthOf(interval),
          ),
          color: colorOf(index),
          width: 2.0,
        ),
    ];
    return SectionCard(
      title: tr(
        'Interwały nałożone na siebie',
        'Intervals on top of each other',
      ),
      note: tr(
        'Każda linia zaczyna się razem z interwałem i obejmuje przerwę po nim. '
            'Szare tło to wysiłek.',
        'Each line starts with the interval and covers the recovery after it. '
            'The grey background is the work.',
      ),
      children: [
        HeartRateChart(
          height: 220,
          lines: lines,
          window: (from: Duration.zero, to: end),
          bands: [(from: Duration.zero, to: work, label: '')],
          describe: (moment) => [
            formatClock(moment),
            for (final (index, line) in lines.indexed)
              if (line.beats.elementAtOrNull(moment.inSeconds) case final beats?
                  when beats != HeartRateTrack.missing)
                '${shown[index].number}: $beats',
          ].map(noBreak).join(' · '),
          semanticsLabel: tr(
            'Tętno w interwałach od wspólnego początku',
            'Heart rate in the intervals from a common start',
          ),
        ),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final (index, interval) in shown.indexed)
              ChartKey(color: colorOf(index), label: '${interval.number}'),
          ],
        ),
      ],
    );
  }
}

/// Kreska w kolorze linii z jej nazwą.
class ChartKey extends StatelessWidget {
  const ChartKey({super.key, required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      Container(
        width: 16,
        height: 3,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      Flexible(
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
    ],
  );
}
