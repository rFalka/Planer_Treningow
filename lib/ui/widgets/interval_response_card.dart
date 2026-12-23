import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_analysis.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import 'comparison_table.dart';
import 'heart_rate_columns.dart';
import 'section_card.dart';

/// Pierwszy i ostatni interwał obok siebie: jak serce znosiło powtarzanie tej
/// samej pracy.
class IntervalResponseCard extends StatelessWidget {
  const IntervalResponseCard(
    this.analysis, {
    super.key,
    this.others = const [],
  });

  final HeartRateAnalysis analysis;

  /// Wiersze z innych pomiarów, np. praca i oddechy.
  final List<ComparedNumber> others;

  /// Czy interwały są takie same, więc jest co porównywać.
  static bool fits(HeartRateAnalysis analysis) =>
      analysis.comparable.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final (first, last) = (analysis.comparable.first, analysis.comparable.last);
    return SectionCard(
      title: tr('Od pierwszego do ostatniego', 'From the first to the last'),
      note: tr(
        'Przy równej pracy tętno z interwału na interwał rośnie, szybciej '
            'dochodzi do góry, a po wysiłku spada wolniej. Im mniejsze '
            'różnice w tym samym schemacie, tym lepiej zniesiony trening.',
        'With steady work the heart rate rises from interval to interval, '
            'gets up faster and falls more slowly afterwards. The smaller '
            'the differences in the same scheme, the better the workout was '
            'tolerated.',
      ),
      children: [
        ComparisonTable(
          title: tr('Interwał', 'Interval'),
          names: (before: '${first.number}', after: '${last.number}'),
          rows: [
            ...others,
            _beats(
              tr('Tętno pod koniec', 'Heart rate at the end'),
              first.atEnd,
              last.atEnd,
            ),
            if ((first.nearMaxAfter, last.nearMaxAfter) case (
              final before?,
              final after?,
            ))
              (
                label: tr('Czas do 90% maks.', 'Time to 90% of max'),
                before: formatClock(before),
                after: formatClock(after),
                change: _signedClock(after - before),
              ),
            ?_drop(analysis.dropTime, first.drop, last.drop),
            ?_drop(analysis.longDropTime, first.longDrop, last.longDrop),
          ].nonNulls.toList(),
        ),
      ],
    );
  }

  static ComparedNumber? _beats(String label, double? before, double? after) =>
      before == null || after == null
      ? null
      : (
          label: label,
          before: '${before.round()}',
          after: '${after.round()}',
          change: formatSigned(after.round() - before.round()),
        );

  /// Zmiana spadku: „+3” znaczy, że tętno spadło o 3 mniej.
  static ComparedNumber? _drop(Duration? time, int? before, int? after) =>
      time == null || before == null || after == null
      ? null
      : (
          label: tr(
            'Spadek po ${formatDropTime(time)}',
            'Drop after ${formatDropTime(time)}',
          ),
          before: formatDrop(before),
          after: formatDrop(after),
          change: formatSigned(before - after),
        );

  static String _signedClock(Duration change) => change == Duration.zero
      ? '0:00'
      : change.isNegative
      ? '−${formatClock(-change)}'
      : '+${formatClock(change)}';
}

/// Np. „60 s” albo „2 min”.
String formatDropTime(Duration time) => noBreak(
  time.inSeconds > 60 ? '${time.inMinutes} min' : '${time.inSeconds} s',
);
