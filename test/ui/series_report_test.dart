import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/recording_analysis.dart';
import 'package:planer_treningow/domain/recording/workout_series.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';
import 'package:planer_treningow/ui/recording/report.dart';
import 'package:planer_treningow/ui/recording/series_numbers.dart';
import 'package:planer_treningow/ui/recording/series_report.dart';

import '../recordings.dart';

/// Interwały 4 × 4 min zrobione [day] dni po 1 czerwca.
RecordingAnalysis _workout(
  int day,
  double beats, {
  double work = 4,
  int maxHeartRate = 200,
}) => RecordingAnalysis(
  recording: evenIntervals(
    start: DateTime.utc(2026, 6, 1 + day, 16),
    work: work,
    beats: beats,
  ),
  split: WorkoutSplit(evenWork()),
  zones: HeartRateZones.fromMax(maxHeartRate),
);

WorkoutSeries _weekly(List<double> beats) => WorkoutSeries([
  for (final (index, value) in beats.indexed) _workout(index * 7, value),
]);

SeriesReport _report(
  WorkoutSeries series, {
  SeriesMetric metric = SeriesMetric.sameWorkBeats,
  Set<ReportSection>? sections,
  String comment = '',
  String author = '',
}) => SeriesReport(
  SeriesNumbers(series),
  metric: metric,
  zones: null,
  sections: sections ?? SeriesReport.sectionsOf(series, metric: metric).toSet(),
  comment: comment,
  author: author,
);

/// Akapity wiadomości ze zwykłymi spacjami, żeby dało się je porównać.
List<String> _paragraphs(SeriesReport report) =>
    report.message.replaceAll('\u00A0', ' ').split('\n\n');

void main() {
  final june = _weekly([180, 176, 172, 168]);

  test('wiadomość ma wniosek, wskaźniki, treningi i podpis', () {
    final paragraphs = _paragraphs(
      _report(june, comment: ' Tak trzymaj! ', author: 'Trener'),
    );
    expect(paragraphs.first, 'Bieg, 1 cze – 22 cze 2026');
    expect(paragraphs[1], 'Tak trzymaj!');
    expect(
      paragraphs[2],
      'Treningi: 4\nInterwały: 4 × 4:00\nOkres: 3 tygodnie',
    );
    // Objaśnienie, co zwykle znaczy zmiana, jest dla trenera.
    expect(paragraphs[3], 'Przy tej samej pracy tętno spadło o 12');
    expect(
      paragraphs[4],
      startsWith('Wskaźniki\nTętno przy tej samej pracy: 180 → 168 (−12)\n'),
    );
    expect(
      paragraphs[5],
      'Treningi\n'
      '1 cze: 4:10/km · tętno 180\n'
      '8 cze: 4:10/km · tętno 176\n'
      '15 cze: 4:10/km · tętno 172\n'
      '22 cze: 4:10/km · tętno 168',
    );
    expect(paragraphs.last, 'Trener');
  });

  group('wniosek zostaje z zastrzeżeniem', () {
    test('gdy zmiana mogła wyjść z samych wahań', () {
      final report = _report(_weekly([171, 169, 172, 170]));
      expect(report.conclusion!.title, 'Bez wyraźnej zmiany');
      expect(report.caution, startsWith('Między początkiem a końcem wyszło '));
      expect(
        _paragraphs(report)[2],
        'Tętno przy tej samej pracy: bez wyraźnej zmiany\n${report.caution}',
      );
    });

    test('gdy przy tętnie maksymalnym rosła też praca', () {
      final series = WorkoutSeries([
        for (final (index, work) in const [3.6, 3.8, 4.0, 4.2].indexed)
          _workout(index * 14, 192, work: work, maxHeartRate: 195),
      ]);
      expect(series.isNearLimit, isTrue);
      final report = _report(series);
      expect(report.caution, startsWith('Praca też rosła'));
      // Zmiana samej pracy takiego zastrzeżenia nie potrzebuje.
      expect(_report(series, metric: SeriesMetric.work).caution, isNull);
    });
  });

  test('wyłączone części znikają', () {
    final report = _report(june, sections: const {});
    expect(report.conclusion, isNull);
    expect(report.caution, isNull);
    expect(_paragraphs(report), [
      'Bieg, 1 cze – 22 cze 2026',
      'Treningi: 4\nInterwały: 4 × 4:00\nOkres: 3 tygodnie',
    ]);
    // Same liczby z góry.
    expect(report.parts, hasLength(1));
  });

  test('wykresów tętna nie ma w wiadomości', () {
    expect(SeriesSection.values.where((section) => section.isInMessage), [
      SeriesSection.conclusion,
      SeriesSection.changes,
      SeriesSection.workouts,
    ]);
  });

  test('do wyboru są tylko części, na które są dane', () {
    List<SeriesSection> sectionsOf(WorkoutSeries series) =>
        SeriesReport.sectionsOf(series, metric: series.metrics.firstOrNull);
    expect(sectionsOf(june), SeriesSection.values);
    // Dwa treningi nie mają jeszcze kierunku zmian.
    expect(sectionsOf(_weekly([180, 176])), [
      SeriesSection.heartRate,
      SeriesSection.interval,
      SeriesSection.workouts,
    ]);
    final steady = WorkoutSeries([
      for (var day = 0; day < 3; day++)
        RecordingAnalysis(
          recording: recordingOf(const [
            (1500, 0.6),
          ], start: DateTime.utc(2026, 6, 1 + day)),
          split: WorkoutSplit([rangeOf(0, 1500)]),
        ),
    ]);
    // W ciągłym biegu nie ma czego uśredniać.
    expect(sectionsOf(steady), isNot(contains(SeriesSection.interval)));
    expect(sectionsOf(steady), contains(SeriesSection.heartRate));
    final unmeasured = WorkoutSeries([
      for (var day = 0; day < 3; day++)
        RecordingAnalysis(
          recording: recordingOf(
            const [(1500, 0.6)],
            channels: const {Channel.speed},
            start: DateTime.utc(2026, 6, 1 + day),
          ),
          split: WorkoutSplit([rangeOf(0, 1500)]),
        ),
    ]);
    expect(sectionsOf(unmeasured), isNot(contains(SeriesSection.heartRate)));
    expect(sectionsOf(unmeasured), contains(SeriesSection.workouts));
    // Bez tętna nie ma czego podać przy dacie.
    expect(
      _paragraphs(_report(unmeasured)).last,
      'Treningi\n1 cze\n2 cze\n3 cze',
    );
  });

  group('okres', () {
    WorkoutSeries between(DateTime first, DateTime last) => WorkoutSeries([
      for (final start in [first, last])
        RecordingAnalysis(
          recording: recordingOf(const [(1500, 0.6)], start: start),
          split: WorkoutSplit([rangeOf(0, 1500)]),
        ),
    ]);

    test('ma zawsze rok, a dwa, gdy seria przeszła przez sylwestra', () {
      final report = _report(
        between(DateTime.utc(2025, 12, 28, 12), DateTime.utc(2026, 1, 6, 12)),
      );
      expect(report.date, '28 gru 2025 – 6 sty 2026');
      expect(report.facts.last, (label: 'Okres', value: '9 dni'));
      expect(report.fileName, 'seria-2025-12-28-2026-01-06');
    });

    test('dwa dni pod rząd to jeden dzień', () {
      final report = _report(
        between(DateTime.utc(2026, 6, 1, 12), DateTime.utc(2026, 6, 2, 12)),
      );
      expect(report.facts.last, (label: 'Okres', value: '1 dzień'));
    });

    test('jednego dnia to sama data', () {
      final report = _report(
        between(DateTime.utc(2026, 6, 1, 8), DateTime.utc(2026, 6, 1, 16)),
      );
      expect(report.date, '1 cze 2026');
      expect(report.facts, hasLength(1));
      // Treningi rozróżnia wtedy godzina.
      expect(
        _paragraphs(report).last,
        matches(RegExp(r'Treningi\n1 cze, \d+:00: .*\n1 cze, \d+:00: ')),
      );
    });
  });

  test('interwały różnej długości mają samą liczbę', () {
    final series = WorkoutSeries([
      for (var day = 0; day < 2; day++)
        RecordingAnalysis(
          recording: Recording(
            activity: Activity.running,
            start: DateTime.utc(2026, 6, 1 + day),
            channels: {
              for (final channel in [Channel.speed, Channel.heartRate])
                channel: pyramid().valuesOf(channel),
            },
          ),
          split: WorkoutSplit(pyramidWork),
        ),
    ]);
    expect(SeriesNumbers(series).pattern, '3');
    // Wystarczy jeden taki trening w serii.
    final mixed = WorkoutSeries([_workout(0, 170), ...series.workouts.take(1)]);
    expect(SeriesNumbers(mixed).pattern, isNot(contains('×')));
  });

  test('niepewny pomiar tętna ma gwiazdkę i objaśnienie', () {
    final gappy = _workout(3, 178);
    final series = WorkoutSeries([
      ...june.workouts,
      RecordingAnalysis(
        recording: gappy.recording.withChannel(Channel.heartRate, [
          for (final (second, beats)
              in gappy.recording.valuesOf(Channel.heartRate).indexed)
            second % 100 < 40 ? Recording.missing : beats,
        ]),
        split: gappy.split,
        zones: gappy.zones,
      ),
    ]);
    final paragraph = _paragraphs(_report(series)).last;
    expect(paragraph, contains('\n4 cze *: 4:10/km'));
    expect(paragraph, endsWith('\n* niepewny pomiar tętna'));
    expect(_report(june).message, isNot(contains('*')));
  });
}
