import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../../domain/heart_rate_analysis.dart';
import '../../domain/language.dart';
import '../../domain/recording/activity.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/recording.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/time_range.dart';
import '../formatting.dart';
import '../widgets/heart_rate_columns.dart';
import '../widgets/interval_heart_rate_cards.dart';
import '../widgets/section_card.dart';
import '../widgets/segmented_pills.dart';

/// Interwały w liczbach: wykonana praca, tętno i technika, każde w osobnym
/// widoku, żeby tabela mieściła się na telefonie.
class IntervalNumbersCard extends StatefulWidget {
  const IntervalNumbersCard(
    this.analysis, {
    super.key,
    required this.onSelected,
  });

  final RecordingAnalysis analysis;

  /// Dostaje numer dotkniętego interwału, od zera.
  final ValueChanged<int> onSelected;

  @override
  State<IntervalNumbersCard> createState() => _IntervalNumbersCardState();
}

class _IntervalNumbersCardState extends State<IntervalNumbersCard> {
  int _view = 0;

  @override
  Widget build(BuildContext context) {
    final analysis = widget.analysis;
    final views = [
      _WorkView(analysis),
      if (analysis.heartRate case final heart?)
        for (final columns in [
          HeartRateColumns.effort(heart),
          HeartRateColumns.recovery(heart),
        ])
          if (!columns.isEmpty) _HeartRateView(heart, columns),
      if (analysis.recording.has(Channel.breathing)) _BreathingView(analysis),
      if (analysis.technique != null) _TechniqueView(analysis),
    ];
    final view = views[_view < views.length ? _view : 0];
    final work = analysis.split.work;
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
            for (var index = 0; index < work.length; index++)
              ['${index + 1}', ...view.cellsOf(index)],
          ],
          summary: [tr('Śr.', 'Avg'), ...view.averages],
          onSelected: widget.onSelected,
        ),
      ],
    );
  }
}

/// Kolumny jednego widoku tabeli.
abstract class _View {
  String get name;
  List<String> get header;
  List<String> cellsOf(int index);

  /// Średnie z wszystkich interwałów.
  List<String> get averages;
  List<String> get notes => const [];
}

/// Kolumna z liczbą dla każdego odcinka.
typedef _Column = ({
  String title,
  double? Function(TimeRange range) value,
  String Function(double value) format,
});

/// Widok, w którym każda kolumna liczy się z samego zapisu.
abstract class _ColumnsView extends _View {
  _ColumnsView(this.analysis);

  final RecordingAnalysis analysis;

  List<_Column> get columns;

  late final List<_Column> _shown = columns;

  @override
  List<String> get header => [for (final column in _shown) column.title];

  @override
  List<String> cellsOf(int index) => [
    for (final column in _shown)
      _cell(column, column.value(analysis.split.work[index])),
  ];

  /// Średnie ważone czasem, bo dłuższy interwał waży więcej.
  @override
  List<String> get averages => [
    for (final column in _shown)
      () {
        var sum = 0.0;
        var time = 0;
        for (final range in analysis.split.work) {
          final value = column.value(range);
          if (value == null) continue;
          sum += value * range.length.inSeconds;
          time += range.length.inSeconds;
        }
        return _cell(column, time == 0 ? null : sum / time);
      }(),
  ];

  static String _cell(_Column column, double? value) =>
      value == null ? '–' : column.format(value);
}

class _WorkView extends _ColumnsView {
  _WorkView(super.analysis);

  bool get _isOnStairs => analysis.recording.activity == Activity.stairs;

  @override
  String get name => tr('Praca', 'Work');

  @override
  List<_Column> get columns {
    final recording = analysis.recording;
    final activity = recording.activity;
    // Jednostka stoi w nagłówku, więc musi być jedna dla całej kolumny.
    final isLong = analysis.split.work.any(
      (range) => (recording.metersIn(range) ?? 0) >= 1000,
    );
    return [
      (
        title: tr('Czas', 'Time'),
        value: (range) => range.length.inSeconds.toDouble(),
        format: (value) => formatClock(Duration(seconds: value.round())),
      ),
      if (recording.has(Channel.distance))
        (
          title: isLong ? 'km' : 'm',
          value: recording.metersIn,
          format: (value) =>
              isLong ? formatDecimals(value / 1000, 2) : '${value.round()}',
        ),
      for (final channel in const [
        Channel.speed,
        Channel.power,
        Channel.cadence,
      ])
        if (recording.has(channel))
          (
            title: channel.headerIn(activity),
            value: (range) => recording.average(channel, range),
            format: (value) => channel.plain(value, activity),
          ),
      if (_isOnStairs)
        (
          title: tr('w górę', 'climb'),
          value: analysis.climbedIn,
          format: (value) => '${value.round()} m',
        ),
    ];
  }

  @override
  List<String> get notes => [
    if (_isOnStairs)
      tr(
        'W górę: kroki razy wysokość stopnia.',
        'Climb: steps times the step height.',
      ),
  ];
}

/// Oddechy na minutę z pasa na klatce.
class _BreathingView extends _ColumnsView {
  _BreathingView(super.analysis);

  @override
  String get name => tr('Oddech', 'Breathing');

  Recording get _recording => analysis.recording;

  @override
  List<_Column> get columns => [
    (
      title: tr('Śr.', 'Avg'),
      value: (range) => _recording.average(Channel.breathing, range),
      format: _whole,
    ),
    (
      title: tr('Koniec', 'End'),
      value: (range) => _recording.average(Channel.breathing, range.ending),
      format: _whole,
    ),
    (
      title: tr('Maks.', 'Max'),
      value: (range) => _recording.rangeOf(Channel.breathing, range)?.highest,
      format: _whole,
    ),
  ];

  static String _whole(double value) => '${value.round()}';

  @override
  List<String> get notes => [
    tr(
      'Oddechy na minutę, koniec to ostatnie 30 s. Zmieniają się szybciej niż '
          'tętno i bliżej idą za tym, jak ciężko się czujesz.',
      'Breaths per minute, the end is the last 30 s. They change faster than '
          'the heart rate and follow closer how hard it feels.',
    ),
  ];
}

class _TechniqueView extends _ColumnsView {
  _TechniqueView(super.analysis);

  @override
  String get name => tr('Technika', 'Technique');

  @override
  List<_Column> get columns => [
    for (final trait in analysis.technique!.traits)
      (
        title: switch (trait.channel) {
          Channel.contactTime => tr('Kontakt', 'Contact'),
          Channel.oscillation => tr('Oscylacja', 'Oscillation'),
          Channel.stepLength => tr('Krok', 'Step'),
          _ => trait.channel.labelIn(analysis.recording.activity),
        },
        value: (range) => analysis.techniqueIn(trait.channel, range),
        format: (value) =>
            trait.channel.plain(value, analysis.recording.activity),
      ),
  ];

  @override
  List<String> get notes => [
    [
      for (final trait in analysis.technique!.traits)
        '${trait.channel.labelIn(analysis.recording.activity)}: '
            '${trait.channel.unitIn(analysis.recording.activity)}',
    ].join(', '),
  ].map((text) => '$text.').toList();
}

/// Te same kolumny z tętnem co w analizie treningu z aplikacji.
class _HeartRateView extends _View {
  _HeartRateView(this._analysis, this._columns);

  final HeartRateAnalysis _analysis;
  final HeartRateColumns _columns;

  @override
  String get name => _columns.name;

  @override
  List<String> get header => _columns.header;

  @override
  List<String> get notes => _columns.notes;

  @override
  List<String> cellsOf(int index) =>
      _columns.cellsOf(_analysis.intervals[index]);

  @override
  List<String> get averages => _columns.averages;
}
