import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_analysis.dart';
import '../../domain/heart_rate_track.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import 'heart_rate_chart.dart';
import 'section_card.dart';

/// Tętno w kolejnych interwałach, wiersz po wierszu.
class IntervalTableCard extends StatefulWidget {
  const IntervalTableCard(this.analysis, {super.key, required this.onSelected});

  final HeartRateAnalysis analysis;

  /// Po dotknięciu wiersza.
  final ValueChanged<IntervalHeartRate> onSelected;

  @override
  State<IntervalTableCard> createState() => _IntervalTableCardState();
}

class _IntervalTableCardState extends State<IntervalTableCard> {
  bool _showsAll = false;

  /// Więcej wierszy schowałoby wszystko, co jest pod tabelą.
  static const _firstRows = 10;

  HeartRateAnalysis get _analysis => widget.analysis;
  List<IntervalHeartRate> get _intervals => _analysis.intervals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labels = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final isPyramid = _intervals.any(
      (interval) => interval.step.length != _intervals.first.step.length,
    );
    final hasDrop = _intervals.any((interval) => interval.drop != null);
    final hasRest = _intervals.any((interval) => interval.lowestAfter != null);
    final hasZones = _analysis.zones != null;
    final isLong = _intervals.length > _firstRows + 2 && !_showsAll;
    return SectionCard(
      title: tr('Interwały', 'Intervals'),
      note: [
        if (hasDrop)
          tr(
            'Spadek: o ile uderzeń niższe tętno '
                '${_analysis.dropTime!.inSeconds} s po końcu interwału.',
            'Drop: how many beats lower the heart rate is '
                '${_analysis.dropTime!.inSeconds} s after the interval ends.',
          ),
        if (hasRest)
          tr('Min.: najniższe w przerwie.', 'Min: the lowest in the recovery.'),
        tr(
          'Dotknij wiersza, żeby zaznaczyć interwał na wykresie.',
          'Tap a row to select the interval on the chart.',
        ),
      ].join(' '),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _row(
              [
                '',
                tr('Śr.', 'Avg'),
                tr('Maks.', 'Max'),
                if (hasDrop) tr('Spadek', 'Drop'),
                if (hasRest) tr('Min.', 'Min'),
                if (hasZones) '≥90%',
              ],
              style: labels,
              isPyramid: isPyramid,
            ),
            for (final interval in _intervals.take(
              isLong ? _firstRows : _intervals.length,
            )) ...[
              const Divider(indent: 0),
              Semantics(
                button: true,
                child: InkWell(
                  onTap: () => widget.onSelected(interval),
                  borderRadius: BorderRadius.circular(8),
                  child: _row(
                    [
                      isPyramid
                          ? '${interval.number} · ${interval.step.length}'
                          : '${interval.number}',
                      interval.average?.round().toString() ?? '–',
                      interval.highest?.toString() ?? '–',
                      if (hasDrop) formatDrop(interval.drop),
                      if (hasRest) interval.lowestAfter?.toString() ?? '–',
                      if (hasZones)
                        switch (interval.timeNearMax) {
                          final time? => formatClock(time),
                          null => '–',
                        },
                    ],
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    isPyramid: isPyramid,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (isLong)
          TextButton(
            onPressed: () => setState(() => _showsAll = true),
            child: Text(
              tr(
                'Pokaż wszystkie (${_intervals.length})',
                'Show all (${_intervals.length})',
              ),
            ),
          ),
      ],
    );
  }

  static Widget _row(
    List<String> cells, {
    required TextStyle? style,
    required bool isPyramid,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      spacing: 4,
      children: [
        for (final (index, cell) in cells.indexed)
          Expanded(
            // Numer jest wąski, a z długością interwału dwa razy szerszy.
            flex: index > 0 ? 4 : (isPyramid ? 6 : 2),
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
