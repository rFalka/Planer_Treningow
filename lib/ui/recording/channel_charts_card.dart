import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_zones.dart';
import '../../domain/language.dart';
import '../../domain/recording/activity.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/recording.dart';
import '../../domain/recording/workout_split.dart';
import '../../domain/time_range.dart';
import '../formatting.dart';
import '../widgets/chart_axis.dart';
import '../widgets/time_chart.dart';

/// Wykresy z pliku, jeden pod drugim, na wspólnej osi czasu.
///
/// Wskazanie chwili albo zaznaczenie na jednym widać na wszystkich, więc nie
/// trzeba szukać tego samego miejsca kilka razy.
class ChannelChartsCard extends StatefulWidget {
  const ChannelChartsCard({
    super.key,
    required this.recording,
    required this.split,
    required this.window,
    required this.zones,
    required this.selection,
    required this.onSelected,
    required this.children,
  });

  final Recording recording;
  final WorkoutSplit split;

  /// Widoczna część zapisu.
  final TimeRange window;
  final HeartRateZones? zones;
  final TimeRange? selection;
  final ValueChanged<TimeRange?> onSelected;

  /// Liczby i przyciski pod wykresami.
  final List<Widget> children;

  @override
  State<ChannelChartsCard> createState() => _ChannelChartsCardState();
}

class _ChannelChartsCardState extends State<ChannelChartsCard> {
  /// Wskazana chwila, wspólna dla wszystkich wykresów. Osobno, żeby ruch
  /// kursora nie budował od nowa całego ekranu.
  final _pointed = ValueNotifier<Duration?>(null);

  late Set<Channel> _shown = _firstShown;

  /// Na początek dwa najważniejsze wykresy; resztę włącza się dotknięciem.
  Set<Channel> get _firstShown {
    final Recording(:activity, :charted) = widget.recording;
    return {
      ?charted.firstOrNull,
      // Na rowerze i wioślarzu o wysiłku mówi moc, a nie prędkość.
      if (activity != Activity.running && charted.contains(Channel.power))
        Channel.power
      else
        ...charted.skip(1).take(1),
    };
  }

  /// Wygładzone wartości, żeby nie liczyć ich przy każdym zaznaczeniu.
  final _smoothed = <(Channel, int), List<double>>{};

  @override
  void didUpdateWidget(ChannelChartsCard old) {
    super.didUpdateWidget(old);
    if (old.window != widget.window) _pointed.value = null;
    if (old.recording == widget.recording) return;
    _smoothed.clear();
    _pointed.value = null;
    if (!_shown.any(widget.recording.charted.contains)) _shown = _firstShown;
  }

  @override
  void dispose() {
    _pointed.dispose();
    super.dispose();
  }

  void _toggle(Channel channel) => setState(() {
    _shown = _shown.contains(channel)
        ? ({..._shown}..remove(channel))
        : {..._shown, channel};
  });

  /// Moc i prędkość skaczą z sekundy na sekundę, więc im dłuższy fragment
  /// widać, tym mocniej są wygładzone.
  List<double> _valuesOf(Channel channel) {
    final width = switch (channel) {
      Channel.power ||
      Channel.speed ||
      Channel.stepLength => math.max(3, widget.window.length.inSeconds ~/ 300),
      _ => 1,
    };
    return _smoothed.putIfAbsent((
      channel,
      width,
    ), () => widget.recording.smoothedOf(channel, width));
  }

  ValueAxis _axisOf(Channel channel) =>
      axisOf(channel, widget.recording.activity, zones: widget.zones);

  @override
  Widget build(BuildContext context) {
    final charted = widget.recording.charted;
    final shown = [
      for (final channel in charted)
        if (_shown.contains(channel)) channel,
    ];
    final margins = marginsFor([for (final channel in shown) _axisOf(channel)]);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (charted.length > 1)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final channel in charted)
                    FilterChip(
                      label: Text(channel.labelIn(widget.recording.activity)),
                      selected: _shown.contains(channel),
                      // Bez żadnego wykresu nie byłoby gdzie zaznaczać.
                      onSelected: shown.length == 1 && shown.contains(channel)
                          ? null
                          : (_) => _toggle(channel),
                    ),
                ],
              ),
            for (final channel in shown)
              _ChannelChart(
                channel: channel,
                recording: widget.recording,
                values: _valuesOf(channel),
                axis: _axisOf(channel),
                margins: margins,
                split: widget.split,
                window: widget.window,
                height: shown.length > 1 ? 150 : 230,
                selection: widget.selection,
                onSelected: widget.onSelected,
                pointed: _pointed,
              ),
            ...widget.children,
          ],
        ),
      ),
    );
  }
}

/// Jeden wykres z nazwą i wartością: we wskazanej chwili albo średnią.
class _ChannelChart extends StatelessWidget {
  const _ChannelChart({
    required this.channel,
    required this.recording,
    required this.values,
    required this.axis,
    required this.margins,
    required this.split,
    required this.window,
    required this.height,
    required this.selection,
    required this.onSelected,
    required this.pointed,
  });

  final Channel channel;
  final Recording recording;
  final List<double> values;
  final ValueAxis axis;
  final ChartMargins margins;
  final WorkoutSplit split;
  final TimeRange window;
  final double height;
  final TimeRange? selection;
  final ValueChanged<TimeRange?> onSelected;
  final ValueNotifier<Duration?> pointed;

  Activity get _activity => recording.activity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = channel.labelIn(_activity);
    final summary = describeRange(channel, recording, selection ?? window);
    return ValueListenableBuilder(
      valueListenable: pointed,
      builder: (context, moment, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 8,
            children: [
              Text(name, style: theme.textTheme.titleSmall),
              Expanded(
                child: Text(
                  moment == null
                      ? summary
                      : '${formatClock(moment)} · ${_valueAt(moment)}',
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          TimeChart(
            lines: [
              (values: values, color: theme.colorScheme.tertiary, width: 1.8),
            ],
            axis: axis,
            margins: margins,
            window: window,
            height: height,
            bands: splitBands(split),
            semanticsLabel: '$name: $summary',
            selection: selection,
            onSelected: onSelected,
            pointed: moment,
            onPointed: (moment) => pointed.value = moment,
          ),
        ],
      ),
    );
  }

  String _valueAt(Duration moment) {
    final value = values.elementAtOrNull(moment.inSeconds);
    return value == null || value.isNaN
        ? tr('bez pomiaru', 'no reading')
        : channel.format(value, _activity);
  }
}

/// Kanał we fragmencie w skrócie, np. „śr. 165, maks. 178 ud./min”.
String describeRange(Channel channel, Recording recording, TimeRange range) {
  final activity = recording.activity;
  final numbers = recording.rangeOf(channel, range);
  if (numbers == null) return tr('bez pomiaru', 'no reading');
  final average = channel.plain(numbers.average, activity);
  final highest = channel.plain(numbers.highest, activity);
  final unit = channel.unitIn(activity);
  return switch (channel) {
    Channel.heartRate || Channel.power => tr(
      'śr. $average, maks. $highest $unit',
      'avg $average, max $highest $unit',
    ),
    // Średnia wysokość niczego nie mówi.
    Channel.altitude => '${channel.plain(numbers.lowest, activity)}–$highest m',
    _ => tr(
      'śr. ${channel.format(numbers.average, activity)}',
      'avg ${channel.format(numbers.average, activity)}',
    ),
  };
}

/// Oś pionowa dobrana do kanału.
ValueAxis axisOf(Channel channel, Activity activity, {HeartRateZones? zones}) =>
    switch (channel) {
      Channel.heartRate => HeartRateAxis(zones),
      Channel.speed => SpeedAxis(activity.speedUnit),
      Channel.stepLength => const PlainAxis(digits: 1, least: 0.4),
      Channel.oscillation => const PlainAxis(least: 4),
      Channel.power || Channel.contactTime => const PlainAxis(least: 50),
      _ => const PlainAxis(least: 20),
    };

/// Tła interwałów z numerami. Jeden ciągły wysiłek zaznacza się tylko wtedy,
/// gdy nie obejmuje całego zapisu.
List<ChartBand> splitBands(WorkoutSplit split) => [
  for (final (index, range) in split.work.indexed)
    (
      from: range.from,
      to: range.to,
      label: split.hasIntervals ? '${index + 1}' : '',
    ),
];
