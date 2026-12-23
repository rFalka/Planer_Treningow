import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/recording/heart_cost.dart';
import '../../domain/recording/recording.dart';
import '../formatting.dart';
import '../widgets/chart_axis.dart';
import '../widgets/section_card.dart';
import '../widgets/time_chart.dart';

/// Od kiedy w długim wysiłku ta sama praca kosztuje serce wyraźnie więcej.
class HeartCostCard extends StatelessWidget {
  HeartCostCard(this.cost, {super.key, required this.recording});

  final HeartCost cost;
  final Recording recording;

  /// O ile procent wyższy był koszt w kolejnych sekundach: punkty z minut
  /// połączone prostą.
  late final List<double> _values = () {
    final values = List.filled(recording.seconds, Recording.missing);
    int? last;
    for (final (:moment, :cost) in cost.points) {
      final second = moment.inSeconds;
      if (cost == null || second >= values.length) {
        last = null;
        continue;
      }
      values[second] = (cost - 1) * 100;
      if (last case final from?) {
        for (var step = 1; step < second - from; step++) {
          values[from + step] =
              values[from] +
              (values[second] - values[from]) * step / (second - from);
        }
      }
      last = second;
    }
    return values;
  }();

  static String _percent(double share) => '${(share * 100 - 100).round()}%';

  String get _conclusion => switch (cost.risesFrom) {
    final moment? => tr(
      'Od ${formatClock(moment)} ta sama praca kosztowała co najmniej o 5% '
          'więcej uderzeń, a pod koniec o ${_percent(cost.last)}.',
      'From ${formatClock(moment)} the same work took at least 5% more beats, '
          'and ${_percent(cost.last)} more at the end.',
    ),
    null when cost.highest < 1.05 => tr(
      'Do końca ta sama praca kosztowała najwyżej o '
          '${_percent(cost.highest)} więcej uderzeń. To dobra wytrzymałość.',
      'To the end the same work took at most ${_percent(cost.highest)} more '
          'beats. That is good endurance.',
    ),
    null => tr(
      'Koszt chwilami rósł o ${_percent(cost.highest)}, ale potem wracał.',
      'The cost went up by ${_percent(cost.highest)} at times, but came back.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: tr('Koszt tej samej pracy', 'Cost of the same work'),
      note: tr(
        'Uderzenia serca na jednostkę pracy względem 10 minut po rozgrzaniu. '
            'Im później i mniej rosną, tym lepsza wytrzymałość, ale podnosi '
            'je też upał i odwodnienie.',
        'Heartbeats per unit of work against 10 minutes after warming up. The '
            'later and the less they rise, the better the endurance, but heat '
            'and dehydration raise them too.',
      ),
      children: [
        Text(_conclusion, style: theme.textTheme.bodyMedium),
        TimeChart(
          height: 180,
          lines: [
            (values: _values, color: theme.colorScheme.tertiary, width: 2),
          ],
          axis: const PercentAxis(),
          window: recording.whole,
          bands: [
            if (cost.risesFrom case final from?)
              (from: from, to: recording.length, label: ''),
          ],
          describe: (moment) => [
            formatClock(moment),
            if (_values.elementAtOrNull(moment.inSeconds) case final value?
                when !value.isNaN)
              const PercentAxis().label(value),
          ].join(' · '),
          semanticsLabel: _conclusion,
        ),
      ],
    );
  }
}
