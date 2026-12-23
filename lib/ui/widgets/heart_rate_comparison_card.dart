import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_progress.dart';
import '../../domain/heart_rate_analysis.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import 'interval_heart_rate_cards.dart';
import 'section_card.dart';

/// Dwa treningi tego samego protokołu, liczba przy liczbie.
class HeartRateComparisonCard extends StatelessWidget {
  const HeartRateComparisonCard({
    super.key,
    required this.current,
    required this.other,
    required this.choices,
    required this.onChosen,
  });

  final HeartRateAnalysis current;
  final HeartRateAnalysis other;

  /// Treningi, z którymi da się porównać, od najnowszego.
  final List<EnduranceEntry> choices;
  final ValueChanged<EnduranceEntry> onChosen;

  static String _planOf(HeartRateAnalysis analysis) =>
      analysis.entry.exercise.protocol.shortSummary;

  /// Różnica, której nie widać w skróconym zapisie protokołu.
  bool get _differsInRest =>
      _planOf(other) == _planOf(current) &&
      other.entry.exercise.protocol != current.entry.exercise.protocol;

  /// Wiersze, w których obie analizy mają wartość.
  List<({String label, String before, String now})> get _rows {
    final rows = <({String label, String before, String now})>[];
    void add(String label, String? Function(HeartRateAnalysis) describe) {
      if ((describe(other), describe(current)) case (
        final before?,
        final now?,
      )) {
        rows.add((label: label, before: before, now: now));
      }
    }

    if (_planOf(other) != _planOf(current)) {
      add(tr('Protokół', 'Protocol'), _planOf);
    }
    final metric = current.entry.result.metric;
    if (metric != null && metric == other.entry.result.metric) {
      add(metric.label, (analysis) {
        final output = analysis.entry.result.output;
        return output == null ? null : metric.formatPlain(output);
      });
    }
    // Bez różnicy w nachyleniu wiersz tylko zajmowałby miejsce.
    if (other.entry.incline != current.entry.incline) {
      add(
        tr('Nachylenie (%)', 'Incline (%)'),
        (analysis) => formatNumber(analysis.entry.incline ?? 0),
      );
    }
    add(
      tr('Kroki na minutę', 'Steps per minute'),
      (analysis) => analysis.entry.result.stepsPerMinute?.toString(),
    );
    add('RPE', (analysis) => analysis.entry.result.effort?.toString());
    add(
      tr('Średnio w wysiłku', 'Average in work'),
      (analysis) => analysis.workAverage?.round().toString(),
    );
    add(tr('Maksymalne', 'Maximum'), (analysis) => '${analysis.highest}');
    if (current.dropTime == other.dropTime) {
      if (current.dropTime case final time?) {
        add(
          tr('Spadek po ${time.inSeconds} s', 'Drop after ${time.inSeconds} s'),
          (analysis) => analysis.averageDrop == null
              ? null
              : formatDrop(analysis.averageDrop),
        );
      }
    }
    add(
      tr('Dryf', 'Drift'),
      (analysis) => switch (analysis.drift) {
        final drift? => formatDrift(drift),
        null => null,
      },
    );
    add(
      tr('Powyżej 90%', 'Above 90%'),
      (analysis) => switch (analysis.timeNearMax) {
        final time? => formatClock(time),
        null => null,
      },
    );
    add(tr('Na uderzenie', 'Per beat'), (analysis) => analysis.perBeat?.label);
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labels = theme.textTheme.labelMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return SectionCard(
      title: tr('Porównanie', 'Comparison'),
      note: [
        if (_differsInRest)
          tr(
            'Interwały są takie same, ale różnią się przerwy, rozgrzewka albo '
                'rozchodzenie.',
            'The intervals are the same, but the recoveries, the warm-up or '
                'the cooldown differ.',
          ),
        tr(
          'Tętno przy tym samym wysiłku zmienia się z dnia na dzień o około '
              '3%, a spadek po 60 s o około 25%. Mniejsze różnice nic jeszcze '
              'nie znaczą.',
          'At the same effort heart rate varies by about 3% from day to day, '
              'and the drop after 60 s by about 25%. Smaller differences do '
              'not mean anything yet.',
        ),
      ].join(' '),
      children: [
        if (choices.length > 1)
          PopupMenuButton<EnduranceEntry>(
            tooltip: tr('Wybierz trening', 'Choose a workout'),
            onSelected: onChosen,
            itemBuilder: (_) => [
              for (final entry in choices)
                PopupMenuItem(
                  value: entry,
                  child: Text(describeWorkout(entry)),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                spacing: 4,
                children: [
                  Flexible(
                    child: Text(
                      tr(
                        'Z treningiem: ${describeWorkout(other.entry)}',
                        'With: ${describeWorkout(other.entry)}',
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.tertiary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(Icons.arrow_drop_down_rounded, color: colors.tertiary),
                ],
              ),
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _row(
              '',
              formatShortDate(other.entry.date),
              formatShortDate(current.entry.date),
              styles: (labels, labels, labels),
            ),
            for (final row in _rows) ...[
              const Divider(indent: 0),
              _row(
                row.label,
                row.before,
                row.now,
                styles: (
                  theme.textTheme.bodyMedium,
                  muted,
                  theme.textTheme.bodyLarge,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  static Widget _row(
    String label,
    String before,
    String now, {
    required (TextStyle?, TextStyle?, TextStyle?) styles,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      spacing: 8,
      children: [
        Expanded(flex: 5, child: Text(label, style: styles.$1)),
        for (final (text, style) in [(before, styles.$2), (now, styles.$3)])
          Expanded(
            flex: 4,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(text, style: style),
            ),
          ),
      ],
    ),
  );
}

/// Np. „15 gru · 5 × 3 min”.
String describeWorkout(EnduranceEntry entry) => [
  formatShortDate(entry.date),
  entry.exercise.protocol.shortSummary,
].join(' · ');

/// Dryf ze znakiem, np. „+5%”.
String formatDrift(HeartRateDrift drift) {
  final percent = drift.percent.round();
  return '${percent > 0 ? '+' : ''}${percent < 0 ? '−${-percent}' : percent}%';
}
