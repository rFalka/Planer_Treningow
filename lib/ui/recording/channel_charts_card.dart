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
    this.compared,
    this.channels,
    required this.split,
    required this.window,
    required this.zones,
    required this.selection,
    required this.onSelected,
    required this.children,
    this.legend,
  });

  final Recording recording;

  /// Wcześniejszy trening na tej samej osi czasu; `null` bez porównania.
  final Recording? compared;

  /// Kanały do wyboru; `null` oznacza wszystkie z [recording].
  final List<Channel>? channels;
  final WorkoutSplit split;

  /// Widoczna część zapisu.
  final TimeRange window;
  final HeartRateZones? zones;
  final TimeRange? selection;
  final ValueChanged<TimeRange?> onSelected;

  /// Co znaczą kolory linii, nad pierwszym wykresem.
  final Widget? legend;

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

  List<Channel> get _charted => widget.channels ?? widget.recording.charted;

  /// Na początek tętno i praca; resztę włącza się dotknięciem.
  Set<Channel> get _firstShown {
    final work = widget.recording.mainWork;
    final first = [
      for (final channel in _charted)
        if (channel == Channel.heartRate || channel == work) channel,
    ];
    return {...first.isEmpty ? _charted.take(1) : first};
  }

  /// Wygładzone wartości, żeby nie liczyć ich przy każdym zaznaczeniu.
  final _smoothed = <(Recording, Channel, int), List<double>>{};

  @override
  void didUpdateWidget(ChannelChartsCard old) {
    super.didUpdateWidget(old);
    if (old.window != widget.window) _pointed.value = null;
    if (old.recording == widget.recording && old.compared == widget.compared) {
      return;
    }
    _smoothed.clear();
    _pointed.value = null;
    if (!_shown.any(_charted.contains)) _shown = _firstShown;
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

  List<double> _valuesOf(Channel channel, Recording recording) {
    final width = chartSmoothing(channel, widget.window.length);
    return _smoothed.putIfAbsent((
      recording,
      channel,
      width,
    ), () => recording.smoothedOf(channel, width));
  }

  ValueAxis _axisOf(Channel channel) =>
      axisOf(channel, widget.recording.activity, zones: widget.zones);

  @override
  Widget build(BuildContext context) {
    final charted = _charted;
    final compared = widget.compared;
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
            ?widget.legend,
            for (final channel in shown)
              _ChannelChart(
                channel: channel,
                recording: widget.recording,
                values: _valuesOf(channel, widget.recording),
                compared: compared == null
                    ? null
                    : (
                        recording: compared,
                        values: _valuesOf(channel, compared),
                      ),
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
    required this.compared,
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
  final ({Recording recording, List<double> values})? compared;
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
    final range = selection ?? window;
    final summary = switch (compared) {
      final other? => describeChange(
        channel,
        other.recording,
        recording,
        range,
      ),
      null => describeRange(channel, recording, range),
    };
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
                      : '${formatClock(moment)} · ${_valuesAt(moment)}',
                  textAlign: TextAlign.end,
                  style: _numbers(theme),
                ),
              ),
              if (moment != null && _hasBeatsElsewhere)
                _BeatsAt(_beatsAt(moment), style: _numbers(theme)),
            ],
          ),
          TimeChart(
            lines: [
              if (compared case final other?)
                (
                  values: other.values,
                  color: theme.colorScheme.outline,
                  width: 1.8,
                ),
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

  static TextStyle? _numbers(ThemeData theme) =>
      theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Czy tętno jest w zapisie, ale nie na tym wykresie. Wtedy pokazuje się
  /// obok, bo wykres tętna może być wyłączony albo poza ekranem.
  bool get _hasBeatsElsewhere =>
      channel != Channel.heartRate && recording.has(Channel.heartRate);

  /// Tętno we wskazanej chwili, przy porównaniu z obu treningów.
  String _beatsAt(Duration moment) => [
    for (final recording in [?compared?.recording, recording])
      switch (recording.valueAt(Channel.heartRate, moment)) {
        final beats? => '${beats.round()}',
        null => '–',
      },
  ].join(' → ');

  String _valuesAt(Duration moment) {
    double? at(List<double> values) =>
        switch (values.elementAtOrNull(moment.inSeconds)) {
          final value? when !value.isNaN => value,
          _ => null,
        };
    final value = at(values);
    final text = value == null
        ? tr('bez pomiaru', 'no reading')
        : channel.format(value, _activity);
    return switch (compared) {
      final other? => switch (at(other.values)) {
        final before? => '${channel.plain(before, _activity)} → $text',
        null => '– → $text',
      },
      null => text,
    };
  }
}

/// Serce i tętno obok wartości z innego wykresu.
class _BeatsAt extends StatelessWidget {
  const _BeatsAt(this.beats, {required this.style});

  final String beats;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.only(right: 3),
            child: Icon(
              Icons.favorite_rounded,
              size: 14,
              color: Theme.of(context).colorScheme.tertiary,
            ),
          ),
        ),
        TextSpan(text: beats),
      ],
    ),
    semanticsLabel: '${tr('tętno', 'heart rate')} $beats',
    style: style,
  );
}

/// Z ilu sekund uśredniać punkt na wykresie, na którym widać [length].
///
/// Moc i prędkość skaczą z sekundy na sekundę, więc im dłuższy fragment
/// widać, tym mocniej są wygładzone.
int chartSmoothing(Channel channel, Duration length) => switch (channel) {
  Channel.power ||
  Channel.speed ||
  Channel.stepLength => math.max(3, length.inSeconds ~/ 300),
  _ => 1,
};

/// Średnie z dwóch treningów we fragmencie, np. „śr. 174 → 171 ud./min”.
String describeChange(
  Channel channel,
  Recording before,
  Recording after,
  TimeRange range,
) {
  final activity = after.activity;
  final (from, to) = (
    before.average(channel, range),
    after.average(channel, range),
  );
  if (from == null && to == null) return tr('bez pomiaru', 'no reading');
  final start = from == null ? '–' : channel.plain(from, activity);
  final end = to == null ? '–' : channel.format(to, activity);
  return tr('śr. $start → $end', 'avg $start → $end');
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
