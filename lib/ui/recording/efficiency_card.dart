import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/recording/activity.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/efficiency.dart';
import '../../domain/recording/recording_analysis.dart';
import '../widgets/interval_heart_rate_cards.dart';
import '../widgets/section_card.dart';
import '../widgets/stat_tile.dart';
import 'channel_charts_card.dart';
import 'effort_scatter.dart';

/// Tętno względem tempa, mocy albo kroków i to, jak ta zależność psuje się
/// w trakcie treningu.
class EfficiencyCard extends StatelessWidget {
  const EfficiencyCard(this.analysis, {super.key});

  /// Z policzoną wydajnością.
  final RecordingAnalysis analysis;

  Efficiency get _efficiency => analysis.efficiency!;
  Activity get _activity => analysis.recording.activity;
  bool get _isIntervals => analysis.split.hasIntervals;

  String get _title => switch (_efficiency.channel) {
    Channel.power => tr('Tętno względem mocy', 'Heart rate against power'),
    Channel.cadence => tr('Tętno względem kroków', 'Heart rate against steps'),
    _ when _activity.speedUnit.isPace => tr(
      'Tętno względem tempa',
      'Heart rate against pace',
    ),
    _ => tr('Tętno względem prędkości', 'Heart rate against speed'),
  };

  /// Co przypada na uderzenie serca, bo sama jednostka tego nie mówi.
  String get _perBeatLabel => switch (_efficiency.channel) {
    Channel.power => tr('Energia na uderzenie', 'Energy per beat'),
    Channel.cadence => tr('W górę na uderzenie', 'Climb per beat'),
    _ => tr('Droga na uderzenie', 'Distance per beat'),
  };

  String? get _note {
    final notes = [
      if (_efficiency.isFlattened)
        tr(
          'Tempo jest przeliczone na płaski teren.',
          'The pace is converted to flat ground.',
        ),
      if (_efficiency.isVaried)
        _isIntervals
            ? tr(
                'Punkt to interwał: tętno z jego drugiej połowy.',
                'A point is one interval: the heart rate from its second half.',
              )
            : tr(
                'Punkt to minuta albo kilka minut wysiłku.',
                'A point is one or a few minutes of the work.',
              ),
    ];
    return notes.isEmpty ? null : notes.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = _efficiency.change;
    return SectionCard(
      title: _title,
      note: _note,
      children: [
        Wrap(
          spacing: 26,
          runSpacing: 10,
          children: [
            StatTile(label: _perBeatLabel, value: _efficiency.perBeat.label),
            if (change != null)
              StatTile(
                label: _isIntervals
                    ? tr('Zmiana od 2. interwału', 'Change since interval 2')
                    : tr('Zmiana w 2. połowie', 'Change in the second half'),
                value: formatChange(change.percent),
              ),
          ],
        ),
        if (change != null)
          Text(_describe(change), style: theme.textTheme.bodyMedium),
        if (_efficiency.isVaried) ..._scatter(theme.colorScheme),
      ],
    );
  }

  /// Zdanie, które mówi, co ta zmiana znaczy.
  String _describe(EfficiencyChange change) {
    final beats = change.extraBeats.round();
    final size = change.percent.abs();
    if (beats <= 0) {
      return tr(
        'Do końca na to samo tętno przypadało tyle samo pracy albo więcej.',
        'To the end the same heart rate gave the same work or more.',
      );
    }
    final cost = tr(
      'Pod koniec tętno było o $beats wyższe, niż wynikałoby z samej pracy.',
      'At the end the heart rate was $beats higher than the work alone '
          'explains.',
    );
    if (change.intervals != null) return cost;
    return '$cost ${size < 5
        ? tr('Do 5% to dobra wytrzymałość.', 'Up to 5% is good endurance.')
        : size <= 10
        ? tr('5–10% to umiarkowane zmęczenie.', '5–10% is moderate fatigue.')
        : tr('Ponad 10% to dużo.', 'Above 10% is a lot.')}';
  }

  List<Widget> _scatter(ColorScheme colors) {
    final points = _efficiency.points;
    final last = points.map((point) => point.order).reduce(math.max);
    // Od jasnego do ciemnego, bo punkty mają swoją kolejność w czasie.
    Color colorOf(int order) => Color.alphaBlend(
      colors.tertiary.withValues(
        alpha: 0.35 + 0.65 * order / math.max(1, last),
      ),
      colors.surfaceContainer,
    );
    final channel = _efficiency.channel;
    return [
      EffortScatter(
        points: points,
        axis: axisOf(channel, _activity),
        colorOf: (point) => colorOf(point.order),
        isNumbered: _isIntervals,
        describe: (point) => [
          if (_isIntervals)
            tr('interwał ${point.order + 1}', 'interval ${point.order + 1}'),
          channel.format(point.output, _activity),
          Channel.heartRate.format(point.beats, _activity),
        ].join(' · '),
        semanticsLabel: _title,
      ),
      if (!_isIntervals)
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            ChartKey(
              color: colorOf(0),
              label: tr('pierwsza połowa', 'first half'),
            ),
            ChartKey(
              color: colorOf(1),
              label: tr('druga połowa', 'second half'),
            ),
          ],
        ),
    ];
  }
}

/// Zmiana ze znakiem, np. „−5,7%” albo „+1,2%”.
String formatChange(double percent) {
  final tenths = (percent * 10).round();
  final size = formatNumber(tenths.abs() / 10);
  return tenths == 0
      ? '0%'
      : tenths < 0
      ? '−$size%'
      : '+$size%';
}

/// Różnica dwóch procentów w punktach, np. „−1,2 p.p.”, z tego, co widać:
/// −3,2% i −1,1% zawsze daje 2,1.
String formatPoints(double from, double to) {
  double shown(double percent) => (percent * 10).roundToDouble() / 10;
  return formatChange(shown(to) - shown(from))
      .replaceFirst('%', tr(' p.p.', ' pp'));
}
