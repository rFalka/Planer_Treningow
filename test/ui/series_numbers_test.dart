import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording_analysis.dart';
import 'package:planer_treningow/domain/recording/workout_series.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/recording/series_numbers.dart';

import '../recordings.dart';

/// Interwały 4 × 4 min co tydzień, każde z inną pracą i tętnem.
WorkoutSeries _weekly(
  List<({double work, double beats})> workouts, {
  Channel channel = Channel.speed,
  Activity activity = Activity.running,
}) => WorkoutSeries([
  for (final (index, (:work, :beats)) in workouts.indexed)
    RecordingAnalysis(
      recording: evenIntervals(
        start: DateTime.utc(2026, 6, 1 + index * 7, 16),
        work: work,
        beats: beats,
        channel: channel,
        activity: activity,
      ),
      split: WorkoutSplit(evenWork()),
      zones: HeartRateZones.fromMax(200),
    ),
]);

SeriesConclusion _conclusion(WorkoutSeries series, SeriesMetric metric) =>
    SeriesNumbers(series).conclusionFrom(metric, series.trendOf(metric)!);

void main() {
  group('wniosek', () {
    test('o spadku tętna mówi, co go zwykle znaczy', () {
      final (:title, :note) = _conclusion(
        _weekly([
          for (final beats in const [180.0, 176.0, 172.0, 168.0])
            (work: 4, beats: beats),
        ]),
        SeriesMetric.sameWorkBeats,
      );
      expect(title, 'Przy tej samej pracy tętno spadło o 12');
      expect(note, contains('rosnąca wydolność'));
      expect(note, contains('zmęczenie'));
    });

    test('blisko tętna maksymalnego ostrzega przed samym wysiłkiem', () {
      final (:title, :note) = _conclusion(
        _weekly(const [
          (work: 3.8, beats: 192),
          (work: 3.9, beats: 193),
          (work: 4.0, beats: 194),
          (work: 4.1, beats: 195),
          (work: 4.2, beats: 196),
        ]),
        SeriesMetric.sameWorkBeats,
      );
      expect(title, 'Przy tej samej pracy tętno spadło o 10');
      expect(note, startsWith('Praca też rosła'));
    });

    test('o wzroście nie straszy od razu słabszą formą', () {
      final (:title, :note) = _conclusion(
        _weekly([
          for (final beats in const [160.0, 165.0, 170.0, 175.0])
            (work: 4, beats: beats),
        ]),
        SeriesMetric.sameWorkBeats,
      );
      expect(title, 'Przy tej samej pracy tętno wzrosło o 15');
      expect(note, contains('w upale'));
    });

    test('mała zmiana ma obok to, co wychodzi przypadkiem', () {
      final (:title, :note) = _conclusion(
        _weekly([
          for (final beats in const [170.0, 172.0, 169.0, 171.0])
            (work: 4, beats: beats),
        ]),
        SeriesMetric.sameWorkBeats,
      );
      expect(title, 'Bez wyraźnej zmiany');
      expect(note, contains('wyszło 0'));
      // Błąd 3 uderzeń i cztery treningi co tydzień: 2 × 3 × 21 / 15,7.
      expect(note, contains('±9'));
    });

    test('przy tempie liczy w sekundach na kilometr', () {
      final series = _weekly(const [
        (work: 4.0, beats: 170),
        (work: 4.1, beats: 170),
        (work: 4.2, beats: 170),
      ]);
      expect(
        _conclusion(series, SeriesMetric.work).title,
        'Więcej pracy: −0:12',
      );
    });
  });

  test('liczby mają taki zapis jak przy pojedynczym pliku', () {
    final numbers = SeriesNumbers(
      _weekly(
        [
          for (final beats in const [185.0, 184.0, 170.0])
            (work: 104, beats: beats),
        ],
        channel: Channel.cadence,
        activity: Activity.stairs,
      ),
    );
    expect(numbers.labelOf(SeriesMetric.work), 'Kadencja (kroków/min)');
    expect(numbers.format(SeriesMetric.work, 104.4), '104');
    expect(numbers.format(SeriesMetric.nearMax, 12.5), '12:30');
    expect(numbers.formatDifference(SeriesMetric.nearMax, 12.5, 10), '−2:30');
    expect(numbers.formatDifference(SeriesMetric.nearMax, 10, 10), '0:00');
    // Widać 7:53 i 12:02.
    expect(
      numbers.formatDifference(SeriesMetric.nearMax, 7.89, 12.03),
      '+4:09',
    );
    expect(numbers.format(SeriesMetric.change, -3.24), '−3,2%');
    expect(
      numbers.formatDifference(SeriesMetric.change, -3, -4.1),
      '−1,1 p.p.',
    );
    // 205,6 i 194,4 widać jako 206 i 194.
    expect(
      numbers.formatDifference(SeriesMetric.sameWorkBeats, 205.6, 194.4),
      '−12',
    );
    expect(numbers.axisLabel(SeriesMetric.nearMax, 7.5), '7,5 min');
  });

  test('dwa treningi jednego dnia różnią się godziną', () {
    RecordingAnalysis at(DateTime start) => RecordingAnalysis(
      recording: evenIntervals(start: start, work: 4, beats: 170),
      split: WorkoutSplit(evenWork()),
    );
    final morning = DateTime(2026, 6, 1, 8, 5);
    final series = WorkoutSeries([
      at(morning.toUtc()),
      at(DateTime(2026, 6, 1, 18, 30).toUtc()),
      at(DateTime(2026, 6, 2, 8).toUtc()),
    ]);
    final numbers = SeriesNumbers(series);
    expect(
      [for (final workout in series.workouts) numbers.nameOf(workout)],
      [
        '${formatShortDate(morning)}, 8:05',
        '${formatShortDate(morning)}, 18:30',
        formatShortDate(DateTime(2026, 6, 2)),
      ],
    );
  });
}
