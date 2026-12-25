import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_zones.dart';
import '../../domain/language.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/recording/workout_series.dart';
import '../../domain/training_break.dart';
import '../formatting.dart';
import '../widgets/numbers_table.dart';
import 'report.dart';
import 'report_blocks.dart';
import 'series_numbers.dart';
import 'series_report_parts.dart';

/// Części raportu z serii treningów.
enum SeriesSection implements ReportSection {
  conclusion,
  changes,
  heartRate,
  interval,
  workouts;

  @override
  String get label => switch (this) {
    conclusion => tr('Wniosek', 'Conclusion'),
    changes => tr('Wskaźniki', 'Metrics'),
    heartRate => tr('Tętno', 'Heart rate'),
    interval => tr('Średni interwał', 'Average interval'),
    workouts => tr('Treningi', 'Workouts'),
  };

  @override
  bool get isInMessage => this != heartRate && this != interval;
}

/// Podsumowanie kilku treningów tego samego typu: co się zmieniło od
/// pierwszego do ostatniego.
class SeriesReport extends Report {
  SeriesReport(
    this.numbers, {
    required this.metric,
    required this.zones,
    required super.sections,
    super.comment,
    super.author,
  });

  final SeriesNumbers numbers;

  /// Wskaźnik, z którego jest wniosek; `null`, gdy żadnego nie da się
  /// policzyć.
  final SeriesMetric? metric;

  /// Strefy na osi tętna.
  final HeartRateZones? zones;

  WorkoutSeries get _series => numbers.series;
  List<RecordingAnalysis> get _workouts => _series.workouts;

  /// Części, na które są dane w tej serii.
  static List<SeriesSection> sectionsOf(
    WorkoutSeries series, {
    required SeriesMetric? metric,
  }) => [
    if (metric != null && series.trendOf(metric) != null)
      SeriesSection.conclusion,
    if (SeriesNumbers(series).trends.isNotEmpty) SeriesSection.changes,
    if (series.overlays.isNotEmpty) SeriesSection.heartRate,
    if (series.overlays.length > 1) SeriesSection.interval,
    SeriesSection.workouts,
  ];

  @override
  String get title => numbers.activity.label;

  /// Od pierwszego do ostatniego dnia, zawsze z rokiem, bo obraz może ktoś
  /// obejrzeć dużo później.
  @override
  String get date {
    final (from, to) = (_dayOf(_workouts.first), _dayOf(_workouts.last));
    final end = formatShortDate(to, today: DateTime(to.year + 1));
    return _days == 0 ? end : '${formatShortDate(from, today: to)} – $end';
  }

  static DateTime _dayOf(RecordingAnalysis workout) =>
      workout.recording.start.toLocal();

  @override
  String get fileName => [
    tr('seria', 'series'),
    for (final workout in [_workouts.first, _workouts.last])
      Report.dayOf(workout.recording.start),
  ].join('-');

  /// Ile było treningów, jakich i przez jaki czas.
  late final List<ReportFact> facts = [
    (label: tr('Treningi', 'Workouts'), value: '${_workouts.length}'),
    if (numbers.pattern case final pattern?)
      (label: tr('Interwały', 'Intervals'), value: pattern),
    if (_days > 0) (label: tr('Okres', 'Period'), value: _describeDays(_days)),
  ];

  int get _days =>
      calendarDays(_dayOf(_workouts.first), _dayOf(_workouts.last));

  static String _describeDays(int days) => days >= 7 && days % 7 == 0
      ? formatWeekCount(days ~/ 7)
      : countOf(days, tr('dzień', 'day'), tr('dni', 'days'), tr('dni', 'days'));

  /// Co się zmieniło w [metric]; `null`, gdy tej części nie ma.
  late final SeriesConclusion? conclusion = switch (metric) {
    final metric? when sections.contains(SeriesSection.conclusion) =>
      switch (_series.trendOf(metric)) {
        final trend? => numbers.conclusionFrom(metric, trend),
        null => null,
      },
    _ => null,
  };

  /// Zastrzeżenie, bez którego wniosek mówiłby za dużo. Zwykłe objaśnienia są
  /// dla trenera i zostają na ekranie serii.
  String? get caution => switch ((conclusion, metric)) {
    (final conclusion?, final metric?)
        when numbers.isUncertain(metric, _series.trendOf(metric)!) =>
      conclusion.note,
    _ => null,
  };

  /// Wniosek w wiadomości. „Bez wyraźnej zmiany” samo nie mówi, czego dotyczy,
  /// a na obrazie stoi nad wykresem z podpisem.
  String? get _headline => switch ((conclusion, metric)) {
    (final conclusion?, final metric?) =>
      _series.trendOf(metric)!.isClear
          ? conclusion.title
          : tr(
              '${numbers.labelOf(metric)}: bez wyraźnej zmiany',
              '${numbers.labelOf(metric)}: no clear change',
            ),
    _ => null,
  };

  List<({SeriesMetric metric, SeriesTrend trend})> get _trends =>
      sections.contains(SeriesSection.changes) ? numbers.trends : const [];

  /// Objaśnienie gwiazdki; `null`, gdy żaden trening jej nie ma.
  String? get _footnote => _workouts.any((workout) => workout.doubts.isNotEmpty)
      ? tr('* niepewny pomiar tętna', '* uncertain heart rate measurement')
      : null;

  @override
  List<Widget> get parts => [
    ReportFacts(facts),
    if ((conclusion, metric) case (final conclusion?, final metric?))
      ReportConclusion(
        numbers,
        metric: metric,
        title: conclusion.title,
        caution: caution,
      ),
    if (_trends case final trends when trends.isNotEmpty)
      ReportTable(
        header: [SeriesSection.changes.label, ...SeriesNumbers.changeHeaders],
        rows: [
          for (final (:metric, :trend) in trends)
            _cellsOf(numbers.changeOf(metric, trend)),
        ],
        // Pogrubiona zmiana jest większa niż zwykłe wahania.
        isStrong: (row, column) => column == 3 && trends[row].trend.isClear,
        labelFlex: 8,
      ),
    for (final (index, section) in const [
      SeriesSection.heartRate,
      SeriesSection.interval,
    ].indexed)
      if (sections.contains(section))
        ReportOverlay(
          _series.overlays[index],
          numbers: numbers,
          zones: zones,
          // Kolory są te same, więc jedna legenda wystarcza na oba wykresy.
          hasLegend:
              section == SeriesSection.heartRate ||
              !sections.contains(SeriesSection.heartRate),
        ),
    if (sections.contains(SeriesSection.workouts))
      ReportWorkouts(
        header: [
          SeriesSection.workouts.label,
          for (final metric in numbers.listed) numbers.headerOf(metric),
        ],
        rows: [
          for (final workout in _workouts) _cellsOf(numbers.rowOf(workout)),
        ],
        footnote: _footnote,
      ),
  ];

  static List<String> _cellsOf(NumbersRow row) => [row.label, ...row.cells];

  @override
  List<String> get paragraphs => [
    [for (final (:label, :value) in facts) '$label: $value'].join('\n'),
    if (_headline case final headline?) [headline, ?caution].join('\n'),
    if (_trends case final trends when trends.isNotEmpty)
      [
        SeriesSection.changes.label,
        for (final (:metric, :trend) in trends)
          switch (numbers.changeOf(metric, trend)) {
            (:final label, cells: [final from, final to, final change]) =>
              '$label: ${noBreak('$from → $to ($change)')}',
            _ => '',
          },
      ].join('\n'),
    if (sections.contains(SeriesSection.workouts))
      [
        SeriesSection.workouts.label,
        for (final workout in _workouts) _line(workout),
        ?_footnote,
      ].join('\n'),
  ];

  /// Np. „5 paź: 81 kroków/min · tętno 179”. Tętno przeliczone na tę samą
  /// pracę jest już wśród wskaźników.
  String _line(RecordingAnalysis workout) {
    final values = [
      for (final metric in numbers.listed)
        if (metric != SeriesMetric.sameWorkBeats)
          if (_series.valueOf(metric, workout) case final value?)
            numbers.describe(metric, value),
    ];
    return keepItems(
      [
        numbers.rowOf(workout).label,
        if (values.isNotEmpty) values.join(' · '),
      ].join(': '),
    );
  }
}
