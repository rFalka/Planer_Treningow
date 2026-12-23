import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_analysis.dart';
import '../../domain/heart_rate_track.dart';
import '../../domain/language.dart';
import '../../domain/time_range.dart';
import '../formatting.dart';
import 'stat_tile.dart';

/// Liczby dla zaznaczonego fragmentu, a bez niego dla całego protokołu.
class HeartRateRangeStats extends StatelessWidget {
  const HeartRateRangeStats({
    super.key,
    required this.analysis,
    this.range,
    this.interval,
    this.whole,
  });

  final HeartRateAnalysis analysis;
  final TimeRange? range;

  /// Nazwa całości; `null` to „Cały protokół”.
  final String? whole;

  /// Interwał, który obejmuje [range], razem z przerwą po nim.
  final IntervalHeartRate? interval;

  String get _title => switch (interval) {
    final interval? => tr(
      'Interwał ${interval.number}',
      'Interval ${interval.number}',
    ),
    null when range == null => whole ?? tr('Cały protokół', 'Whole protocol'),
    null => tr('Zaznaczenie', 'Selection'),
  };

  String _describe(HeartRateRange numbers, Duration length) =>
      switch (interval) {
        IntervalHeartRate(:final end, recovery: _?) => tr(
          'Wysiłek do ${formatClock(end)}, potem przerwa.',
          'Work until ${formatClock(end)}, then the recovery.',
        ),
        _ when range == null => tr(
          'Przeciągnij w bok, żeby zaznaczyć fragment.',
          'Drag sideways to select a part.',
        ),
        _ => _describePace(numbers.change, length),
      };

  /// Np. „Tętno rośnie średnio o 6 na minutę”.
  static String _describePace(int change, Duration length) {
    final tenths = (change / length.inSeconds * 600).round().abs();
    final size = formatNumber(tenths / 10);
    return tenths == 0
        ? tr('Tętno się nie zmienia.', 'The heart rate does not change.')
        : change > 0
        ? tr(
            'Tętno rośnie średnio o $size na minutę.',
            'The heart rate rises by $size a minute on average.',
          )
        : tr(
            'Tętno spada średnio o $size na minutę.',
            'The heart rate falls by $size a minute on average.',
          );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final range = this.range;
    final (:from, :to) = range ?? (from: Duration.zero, to: analysis.length);
    final numbers = analysis.rangeBetween(from, to);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          '$_title · ${formatClock(from)}–${formatClock(to)}',
          style: theme.textTheme.titleMedium,
        ),
        if (numbers == null)
          Text(
            tr(
              'Zegarek nic tu nie zmierzył.',
              'The watch measured nothing here.',
            ),
            style: muted,
          )
        else ...[
          Wrap(
            spacing: 26,
            runSpacing: 8,
            children: [
              StatTile(
                label: tr('Średnie', 'Average'),
                value: '${numbers.average.round()}',
              ),
              StatTile(label: tr('Maks.', 'Max'), value: '${numbers.highest}'),
              StatTile(label: tr('Min.', 'Min'), value: '${numbers.lowest}'),
              if (range != null)
                StatTile(
                  label: tr('Zmiana', 'Change'),
                  value: numbers.change > 0
                      ? '+${numbers.change}'
                      : '${numbers.change}'.replaceFirst('-', '−'),
                ),
            ],
          ),
          Text(_describe(numbers, to - from), style: muted),
        ],
      ],
    );
  }
}
