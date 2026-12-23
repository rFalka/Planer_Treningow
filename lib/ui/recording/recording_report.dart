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

/// Część raportu, którą można pominąć.
enum ReportSection {
  chart,
  intervals,
  metrics,
  zones;

  String get label => switch (this) {
    chart => tr('Wykres', 'Chart'),
    intervals => tr('Interwały', 'Intervals'),
    metrics => tr('Tętno', 'Heart rate'),
    zones => tr('Strefy', 'Zones'),
  };
}

/// Liczba z podpisem.
typedef ReportFact = ({String label, String value});

/// Interwał w raporcie. Brakujące pomiary są puste.
typedef ReportInterval = ({
  String name,
  String time,
  String? work,
  String? average,
  String? highest,
});

/// Podsumowanie treningu dla podopiecznego.
///
/// Wiadomość i obraz biorą treść stąd, więc zawsze mówią to samo. Trasy nie
/// ma w żadnym z nich, bo zdradza, gdzie ktoś mieszka.
class RecordingReport {
  RecordingReport(
    this.analysis, {
    required this.sections,
    String comment = '',
    this.author = '',
  }) : comment = comment.trim();

  final RecordingAnalysis analysis;
  final Set<ReportSection> sections;

  /// Kilka słów od trenera.
  final String comment;

  /// Podpis trenera; pusty, gdy go nie podał.
  final String author;

  /// Części, na które są dane w tym pliku.
  static List<ReportSection> sectionsOf(RecordingAnalysis analysis) => [
    if (analysis.recording.charted.isNotEmpty) ReportSection.chart,
    if (analysis.split.hasIntervals) ReportSection.intervals,
    if (analysis.heartRate case final heart?) ...[
      if (heartRateMetrics(heart).isNotEmpty) ReportSection.metrics,
      if (heart.timeInZones != null) ReportSection.zones,
    ],
  ];

  Recording get _recording => analysis.recording;
  HeartRateAnalysis? get _heart => analysis.heartRate;

  String get title => _recording.activity.label;

  /// Data i godzina; `null`, gdy zegarek jej nie znał.
  String? get date =>
      _recording.hasDate ? formatDateTime(_recording.start.toLocal()) : null;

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

  List<TimeRange> get _work => sections.contains(ReportSection.intervals)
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
    double? mean(double? Function(TimeRange range) valueOf) {
      var sum = 0.0;
      var time = 0;
      for (final range in ranges) {
        final value = valueOf(range);
        if (value == null) continue;
        sum += value * range.length.inSeconds;
        time += range.length.inSeconds;
      }
      return time == 0 ? null : sum / time;
    }

    final channel = _recording.mainWork;
    final work = channel == null
        ? null
        : mean((range) => _recording.average(channel, range));
    final beats = mean((range) => _recording.average(Channel.heartRate, range));
    final highest = mean(
      (range) => _recording.rangeOf(Channel.heartRate, range)?.highest,
    );
    final length = mean((range) => range.length.inSeconds.toDouble())!;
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
    final heart? when sections.contains(ReportSection.metrics) =>
      heartRateMetrics(heart),
    _ => const [],
  };

  /// Czas w strefach, od najwyższej; pusty, gdy ich nie ma.
  late final List<({String name, String range, Duration time, double share})>
  zones = () {
    final (zones, times) = (_heart?.zones, _heart?.timeInZones);
    if (!sections.contains(ReportSection.zones) ||
        zones == null ||
        times == null) {
      return const <
        ({String name, String range, Duration time, double share})
      >[];
    }
    final all = times.fold(Duration.zero, (sum, time) => sum + time);
    return [
      for (var zone = HeartRateZones.count; zone > 0; zone--)
        (
          name: 'Z$zone',
          range: zones.rangeOf(zone),
          time: times[zone],
          share: all == Duration.zero
              ? 0.0
              : times[zone].inSeconds / all.inSeconds,
        ),
    ];
  }();

  /// Cały raport jako zwykły tekst do komunikatora.
  String get message {
    String percent(double share) => '${(share * 100).round()}%';
    return [
      [title, ?date].join(', '),
      if (comment.isNotEmpty) comment,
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
          ReportSection.metrics.label,
          for (final (:label, :value, detail: _) in metrics) '$label: $value',
        ].join('\n'),
      if (zones.isNotEmpty)
        [
          tr('Strefy tętna', 'Heart rate zones'),
          for (final (:name, :range, :time, :share) in zones)
            '$name ($range): ${formatClock(time)}, ${percent(share)}',
        ].join('\n'),
      if (author.isNotEmpty) author,
    ].join('\n\n');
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
