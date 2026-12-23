import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_analysis.dart';
import '../../domain/heart_rate_track.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import 'heart_rate_chart.dart';
import 'section_card.dart';

/// Tabela z interwałami: numer i kilka liczb w każdym wierszu.
class IntervalTable extends StatefulWidget {
  const IntervalTable({
    super.key,
    required this.header,
    required this.rows,
    required this.onSelected,
    this.isNumberWide = false,
    this.summary,
  });

  /// Podpisy kolumn; pierwsza to numer interwału.
  final List<String> header;
  final List<List<String>> rows;

  /// Dostaje numer dotkniętego wiersza, od zera.
  final ValueChanged<int> onSelected;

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
          Semantics(
            button: true,
            child: InkWell(
              onTap: () => widget.onSelected(index),
              borderRadius: BorderRadius.circular(8),
              child: _row(cells, numbers),
            ),
          ),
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
            // Numer jest wąski, a z długością interwału dwa razy szerszy.
            flex: index > 0 ? 4 : (widget.isNumberWide ? 6 : 2),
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

/// Tętno w kolejnych interwałach, wiersz po wierszu.
class IntervalTableCard extends StatelessWidget {
  const IntervalTableCard(this.analysis, {super.key, required this.onSelected});

  final HeartRateAnalysis analysis;

  /// Po dotknięciu wiersza.
  final ValueChanged<IntervalHeartRate> onSelected;

  @override
  Widget build(BuildContext context) {
    final table = HeartRateColumns(analysis);
    final intervals = analysis.intervals;
    final isPyramid = intervals.any(
      (interval) => interval.step.length != intervals.first.step.length,
    );
    return SectionCard(
      title: tr('Interwały', 'Intervals'),
      note: [...table.notes, tapToSelect].join(' '),
      children: [
        IntervalTable(
          header: ['', ...table.header],
          rows: [
            for (final interval in intervals)
              [
                isPyramid
                    ? '${interval.number} · ${interval.step.length}'
                    : '${interval.number}',
                ...table.cellsOf(interval),
              ],
          ],
          isNumberWide: isPyramid,
          onSelected: (index) => onSelected(intervals[index]),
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

/// Kolumny tabeli z tętnem w interwałach. Są tylko te, dla których są dane.
class HeartRateColumns {
  HeartRateColumns(this._analysis);

  final HeartRateAnalysis _analysis;

  late final bool _hasDrop = _analysis.intervals.any(
    (interval) => interval.drop != null,
  );
  late final bool _hasRest = _analysis.intervals.any(
    (interval) => interval.lowestAfter != null,
  );
  late final bool _hasZones = _analysis.zones != null;

  List<String> get header => [
    tr('Śr.', 'Avg'),
    tr('Maks.', 'Max'),
    if (_hasDrop) tr('Spadek', 'Drop'),
    if (_hasRest) tr('Min.', 'Min'),
    if (_hasZones) '≥90%',
  ];

  List<String> cellsOf(IntervalHeartRate interval) => _cells(
    average: interval.average,
    highest: interval.highest,
    drop: interval.drop,
    lowest: interval.lowestAfter,
    nearMax: interval.timeNearMax,
  );

  /// Średnie z wszystkich interwałów.
  List<String> get averages {
    double? mean(num? Function(IntervalHeartRate interval) value) {
      final known = _analysis.intervals.map(value).nonNulls;
      return known.isEmpty
          ? null
          : known.fold(0.0, (sum, value) => sum + value) / known.length;
    }

    return _cells(
      average: mean((interval) => interval.average),
      highest: mean((interval) => interval.highest),
      drop: mean((interval) => interval.drop),
      lowest: mean((interval) => interval.lowestAfter),
      nearMax: switch (mean((interval) => interval.timeNearMax?.inSeconds)) {
        final seconds? => Duration(seconds: seconds.round()),
        null => null,
      },
    );
  }

  List<String> _cells({
    required num? average,
    required num? highest,
    required num? drop,
    required num? lowest,
    required Duration? nearMax,
  }) => [
    average?.round().toString() ?? '–',
    highest?.round().toString() ?? '–',
    if (_hasDrop) formatDrop(drop),
    if (_hasRest) lowest?.round().toString() ?? '–',
    if (_hasZones) nearMax == null ? '–' : formatClock(nearMax),
  ];

  /// Co znaczą kolumny.
  List<String> get notes => [
    if (_hasDrop)
      tr(
        'Spadek: o ile uderzeń niższe tętno '
            '${_analysis.dropTime!.inSeconds} s po końcu interwału.',
        'Drop: how many beats lower the heart rate is '
            '${_analysis.dropTime!.inSeconds} s after the interval ends.',
      ),
    if (_hasRest)
      tr('Min.: najniższe w przerwie.', 'Min: the lowest in the recovery.'),
  ];
}

/// Spadek ze znakiem, np. „−34”, a „+3”, gdy tętno jeszcze rosło.
String formatDrop(num? drop) => switch (drop?.round()) {
  null => '–',
  0 => '0',
  final beats => beats > 0 ? '−$beats' : '+${-beats}',
};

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
