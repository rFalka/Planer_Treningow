import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../../domain/heart_rate_analysis.dart';
import '../../domain/heart_rate_zones.dart';
import '../../domain/language.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/recording.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/time_range.dart';
import '../formatting.dart';
import '../widgets/heart_rate_metrics.dart';
import 'recording_report_parts.dart';
import 'report.dart';
import 'report_blocks.dart';

/// Części raportu z jednego treningu.
enum RecordingSection implements ReportSection {
  chart,
  intervals,
  metrics,
  zones;

  @override
  String get label => switch (this) {
    chart => tr('Wykres', 'Chart'),
    intervals => tr('Interwały', 'Intervals'),
    metrics => tr('Tętno', 'Heart rate'),
    zones => tr('Strefy', 'Zones'),
  };

  @override
  bool get isInMessage => this != chart;
}

/// Czas w jednej strefie tętna i jaka to część całości.
typedef ReportZone = ({String name, String range, String clock, double share});

/// Interwał w raporcie. Brakujące pomiary są puste.
typedef ReportInterval = ({
  String name,
  String time,
  String? work,
  String? average,
  String? highest,
});

/// Podsumowanie jednego treningu.
///
/// Trasy nie ma ani w wiadomości, ani na obrazie, bo zdradza, gdzie ktoś
/// mieszka.
class RecordingReport extends Report {
  RecordingReport(
    this.analysis, {
    required super.sections,
    super.comment,
    super.author,
  });

  final RecordingAnalysis analysis;

  /// Części, na które są dane w tym pliku.
  static List<RecordingSection> sectionsOf(RecordingAnalysis analysis) => [
    if (analysis.recording.charted.isNotEmpty) RecordingSection.chart,
    if (analysis.split.hasIntervals) RecordingSection.intervals,
    if (analysis.heartRate case final heart?) ...[
      if (heartRateMetrics(heart).isNotEmpty) RecordingSection.metrics,
      if (heart.timeInZones != null) RecordingSection.zones,
    ],
  ];

  Recording get _recording => analysis.recording;
  HeartRateAnalysis? get _heart => analysis.heartRate;

  @override
  String get title => _recording.activity.label;

  /// Data i godzina; `null`, gdy zegarek jej nie znał.
  @override
  String? get date =>
      _recording.hasDate ? formatDateTime(_recording.start.toLocal()) : null;

  @override
  String get fileName => [
    tr('trening', 'workout'),
    if (_recording.hasDate) Report.dayOf(_recording.start),
  ].join('-');

  late final List<ReportFact> facts = [
    (label: tr('Czas', 'Time'), value: formatClock(_recording.length)),
    if (_recording.metersIn() case final meters? when meters > 0)
      (label: tr('Dystans', 'Distance'), value: formatDistance(meters)),
    for (final channel in const [Channel.speed, Channel.power])
      if (_recording.average(channel) case final value?)
        (
          label: channel.labelIn(_recording.activity),
          value: channel.format(value, _recording.activity),
        ),
    if (analysis.elevation?.total.up ?? analysis.climbedIn(_recording.whole)
        case final meters? when meters >= 1)
      (label: tr('W górę', 'Climb'), value: '${meters.round()} m'),
    if (_heart case final heart?) ...[
      (label: tr('Śr. tętno', 'Avg HR'), value: '${heart.average.round()}'),
      (label: tr('Maks. tętno', 'Max HR'), value: '${heart.highest}'),
    ],
  ];

  /// Więcej wierszy byłoby na telefonie za drobne, więc zostaje średnia.
  static const _mostIntervals = 10;

  List<TimeRange> get _work => sections.contains(RecordingSection.intervals)
      ? analysis.split.work
      : const [];

  /// Interwały po kolei; puste, gdy jest ich za dużo.
  late final List<ReportInterval> intervals = [
    if (_work.length <= _mostIntervals)
      for (final (index, range) in _work.indexed)
        _describe('${index + 1}', [range]),
  ];

  /// Średnia ze wszystkich interwałów; `null`, gdy ich nie ma.
  late final ReportInterval? average = _work.isEmpty
      ? null
      : _describe(tr('Średnio', 'Average'), _work);

  /// Nagłówek kolumny z pracą, np. „min/km”; `null` bez pomiaru.
  String? get workHeader => _recording.mainWork?.headerIn(_recording.activity);

  ReportInterval _describe(String name, List<TimeRange> ranges) {
    final channel = _recording.mainWork;
    final work = channel == null
        ? null
        : _recording.averageAcross(channel, ranges);
    final beats = _recording.averageAcross(Channel.heartRate, ranges);
    final highest = ranges.meanOf(
      (range) => _recording.rangeOf(Channel.heartRate, range)?.highest,
    );
    final length = ranges.meanOf((range) => range.length.inSeconds.toDouble())!;
    return (
      name: name,
      time: formatClock(Duration(seconds: length.round())),
      work: work == null ? null : channel!.plain(work, _recording.activity),
      average: beats?.round().toString(),
      highest: highest?.round().toString(),
    );
  }

  /// Wskaźniki tętna z objaśnieniami.
  late final List<Metric> metrics = switch (_heart) {
    final heart? when sections.contains(RecordingSection.metrics) =>
      heartRateMetrics(heart),
    _ => const [],
  };

  /// Czas w strefach, od najwyższej; pusty, gdy ich nie ma.
  late final List<ReportZone> zones = () {
    final (zones, times) = (_heart?.zones, _heart?.timeInZones);
    if (!sections.contains(RecordingSection.zones) ||
        zones == null ||
        times == null) {
      return const <ReportZone>[];
    }
    final all = times.fold(Duration.zero, (sum, time) => sum + time);
    final clocks = formatClocks(times);
    return [
      for (var zone = HeartRateZones.count; zone > 0; zone--)
        (
          name: 'Z$zone',
          range: zones.rangeOf(zone),
          clock: clocks[zone],
          share: all == Duration.zero
              ? 0.0
              : times[zone].inSeconds / all.inSeconds,
        ),
    ];
  }();

  @override
  List<Widget> get parts => [
    ReportFacts(facts),
    if (sections.contains(RecordingSection.chart)) ReportCharts(analysis),
    if (average case final average?) _intervalTable(average),
    if (metrics.isNotEmpty) ReportMetrics(metrics),
    if (zones.isNotEmpty) ReportZones(zones),
  ];

  /// Interwały po kolei, a pod nimi pogrubiona średnia.
  ReportTable _intervalTable(ReportInterval average) {
    final hasBeats = average.average != null;
    List<String> cellsOf(ReportInterval interval) => [
      interval.name,
      interval.time,
      if (workHeader != null) interval.work ?? '–',
      if (hasBeats) ...[interval.average ?? '–', interval.highest ?? '–'],
    ];
    return ReportTable(
      header: [
        RecordingSection.intervals.label,
        tr('Czas', 'Time'),
        ?workHeader,
        if (hasBeats) ...[tr('Śr. tętno', 'Avg HR'), tr('Maks.', 'Max')],
      ],
      rows: [
        for (final interval in intervals) cellsOf(interval),
        [
          if (intervals.isEmpty)
            tr('Średnio z ${_work.length}', 'Average of ${_work.length}')
          else
            average.name,
          ...cellsOf(average).skip(1),
        ],
      ],
      isStrong: (row, _) => row == intervals.length,
    );
  }

  @override
  List<String> get paragraphs {
    String percent(double share) => '${(share * 100).round()}%';
    return [
      [for (final (:label, :value) in facts) '$label: $value'].join('\n'),
      if (average case final average?)
        [
          tr('Interwały (${_work.length})', 'Intervals (${_work.length})'),
          for (final interval in intervals)
            '${interval.name}) ${_line(interval)}',
          '${average.name}: ${_line(average)}',
        ].join('\n'),
      if (metrics.isNotEmpty)
        [
          RecordingSection.metrics.label,
          for (final (:label, :value, detail: _) in metrics) '$label: $value',
        ].join('\n'),
      if (zones.isNotEmpty)
        [
          tr('Strefy tętna', 'Heart rate zones'),
          for (final (:name, :range, :clock, :share) in zones)
            '$name ($range): $clock, ${percent(share)}',
        ].join('\n'),
    ];
  }

  /// Np. „9:43 · 91 kroków/min · tętno 183 (maks. 190)”.
  String _line(ReportInterval interval) {
    final channel = _recording.mainWork;
    final unit = switch (channel) {
      Channel.speed when _recording.activity.speedUnit.isPace =>
        _recording.activity.speedUnit.suffix,
      final channel? => ' ${channel.unitIn(_recording.activity)}',
      null => '',
    };
    // Wiersz łamie się tylko między pozycjami.
    return keepItems(
      [
        interval.time,
        if (interval.work case final work?) '$work$unit',
        if ((interval.average, interval.highest) case (
          final average?,
          final highest?,
        ))
          tr(
            'tętno $average (maks. $highest)',
            'heart rate $average (max $highest)',
          ),
      ].join(' · '),
    );
  }
}
