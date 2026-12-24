import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/recording_analysis.dart';
import 'package:planer_treningow/domain/recording/recording_comparison.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';
import 'package:planer_treningow/ui/recording/comparison_numbers.dart';
import 'package:planer_treningow/ui/recording/efficiency_card.dart';
import 'package:planer_treningow/ui/widgets/comparison_table.dart';

import '../recordings.dart';

RecordingAnalysis _intervals({
  required int month,
  required double work,
  required double beats,
  Channel channel = Channel.speed,
  Activity activity = Activity.running,
}) => RecordingAnalysis(
  zones: HeartRateZones.fromMax(200),
  recording: evenIntervals(
    start: DateTime.utc(2026, month, 20, 16),
    work: work,
    beats: beats,
    channel: channel,
    activity: activity,
  ),
  split: WorkoutSplit(evenWork()),
);

ComparedNumber _row(List<ComparedNumber> rows, String label) =>
    rows.singleWhere((row) => row.label == label);

void main() {
  RecordingComparison runs({
    double before = 4,
    double after = 4,
    double beatsBefore = 170,
    double beatsAfter = 170,
  }) => RecordingComparison(
    _intervals(month: 6, work: before, beats: beatsBefore),
    _intervals(month: 7, work: after, beats: beatsAfter),
  );

  test('różnica tempa jest w sekundach, a szybciej ma minus', () {
    final rows = workNumbers(runs(before: 4, after: 4.2));
    final pace = _row(rows, 'Tempo');
    expect(pace.before, '4:10');
    expect(pace.after, '3:58');
    expect(pace.change, '−0:12');
  });

  test('różnica tętna liczy się z tego, co widać', () {
    final beats = _row(
      workNumbers(runs(beatsBefore: 170.4, beatsAfter: 165.6)),
      'Średnie tętno',
    );
    expect((beats.before, beats.after, beats.change), ('170', '166', '−4'));
  });

  group('różnica zawsze zgadza się z liczbami obok', () {
    /// Cztery odcinki z dwóch dni na wybranym kanale pracy.
    ComparedNumber work(
      Channel channel,
      Activity activity,
      double before,
      double after,
      String label,
    ) => _row(
      workNumbers(
        RecordingComparison(
          _intervals(
            month: 6,
            work: before,
            beats: 170,
            channel: channel,
            activity: activity,
          ),
          _intervals(
            month: 7,
            work: after,
            beats: 170,
            channel: channel,
            activity: activity,
          ),
        ),
      ),
      label,
    );

    test('kroki', () {
      // Różnica to 5,2, ale widać 35 i 41.
      final steps = work(
        Channel.cadence,
        Activity.stairs,
        35.4,
        40.6,
        'Kadencja (kroków/min)',
      );
      expect((steps.before, steps.after, steps.change), ('35', '41', '+6'));
    });

    test('prędkość z jednym miejscem po przecinku', () {
      final speed = work(
        Channel.speed,
        Activity.cycling,
        30.04 / 3.6,
        30.16 / 3.6,
        'Prędkość',
      );
      expect(
        (speed.before, speed.after, speed.change),
        ('30,0', '30,2', '+0,2'),
      );
    });

    test('dystans', () {
      RecordingAnalysis ride(int month, double meters) {
        final recording = Recording(
          activity: Activity.cycling,
          start: DateTime.utc(2026, month, 20, 16),
          channels: {
            Channel.distance: [
              for (var second = 0; second <= 600; second++)
                meters * second / 600,
            ],
          },
        );
        return RecordingAnalysis(
          recording: recording,
          split: WorkoutSplit(const []),
        );
      }

      final distance = _row(
        wholeNumbers(RecordingComparison(ride(6, 5004), ride(7, 5016))),
        'Dystans',
      );
      expect(
        (distance.before, distance.after, distance.change),
        ('5 km', '5,02 km', '+20 m'),
      );
    });

    test('zmiana wydajności w punktach procentowych', () {
      expect(formatPoints(-3.16, -1.14), '+2,1 p.p.');
      expect(formatPoints(1.24, 1.16), '0 p.p.');
    });
  });

  test('bez zmiany nie ma znaku', () {
    final rows = wholeNumbers(runs());
    expect(_row(rows, 'Czas').change, '0:00');
    expect(_row(rows, 'Dystans').change, '0 m');
    expect(_row(rows, 'Średnie tętno').change, '0');
  });

  test('wydajność ma zmianę w procentach', () {
    final row = _row(
      workNumbers(runs(beatsBefore: 170, beatsAfter: 160)),
      'Na uderzenie serca',
    );
    expect(row.before, '1,41 m');
    expect(row.after, '1,50 m');
    // 170 / 160.
    expect(row.change, '+6,3%');
  });

  test('bez podziału nie powtarza średnich z całego treningu', () {
    RecordingAnalysis whole(int month, double beats) {
      final analysis = _intervals(month: month, work: 4, beats: beats);
      return RecordingAnalysis(
        recording: analysis.recording,
        split: WorkoutSplit(const []),
      );
    }

    final rows = workNumbers(RecordingComparison(whole(6, 170), whole(7, 160)));
    expect(
      [for (final row in rows) row.label],
      ['Na uderzenie serca', 'Zmiana w trakcie'],
    );
  });

  test('interwały idą po kolei, każdy ze swoją zmianą', () {
    final comparison = runs(beatsBefore: 170, beatsAfter: 165);
    final beats = intervalNumbers(comparison, Channel.heartRate);
    expect([for (final row in beats) row.label], ['1', '2', '3', '4']);
    expect({for (final row in beats) row.change}, {'−5'});
    final pace = intervalNumbers(comparison, Channel.speed);
    expect({for (final row in pace) row.before}, {'4:10'});
  });

  group('wniosek', () {
    test('przy tej samej pracy mówi o tętnie', () {
      expect(
        describeComparison(runs(beatsBefore: 172, beatsAfter: 164)),
        'Przy tej samej pracy tętno było niższe o 8.',
      );
      expect(
        describeComparison(runs(beatsBefore: 164, beatsAfter: 172)),
        'Przy tej samej pracy tętno było wyższe o 8.',
      );
    });

    test('mała różnica to zwykłe wahania', () {
      expect(
        describeComparison(runs(beatsBefore: 170, beatsAfter: 167)),
        startsWith('Wydajność podobna.'),
      );
    });

    test('przy innej pracy przelicza tętno na tę samą', () {
      // 110 uderzeń powyżej spoczynkowego rośnie o 10%, do 121.
      expect(
        describeComparison(runs(before: 4, after: 4.4)),
        'W przeliczeniu na tę samą pracę tętno było niższe o ok. 11. '
        'Praca była większa o 10%.',
      );
      expect(
        describeComparison(runs(before: 4, after: 3.6)),
        'W przeliczeniu na tę samą pracę tętno było wyższe o ok. 11. '
        'Praca była mniejsza o 10%.',
      );
    });

    test('przy zupełnie innej pracy nie zgaduje', () {
      expect(
        describeComparison(runs(before: 4, after: 5)),
        startsWith('Praca różniła się o 25%'),
      );
    });

    test('nie ma go przy różnych dyscyplinach', () {
      final mixed = RecordingComparison(
        _intervals(month: 6, work: 4, beats: 170),
        _intervals(
          month: 7,
          work: 250,
          beats: 160,
          channel: Channel.power,
          activity: Activity.cycling,
        ),
      );
      expect(describeComparison(mixed), isNull);
      expect([
        for (final row in wholeNumbers(mixed)) row.label,
      ], isNot(contains('Dystans')));
      expect(
        [for (final row in workNumbers(mixed)) row.label],
        ['Średnie tętno', 'Spadek po 60\u00A0s'],
      );
    });
  });

  group('części treningu', () {
    /// Rozgrzewka [warmUp] s przy [beats], potem 2 × 4 min przy 170.
    RecordingAnalysis workout({
      required int month,
      required int warmUp,
      required double beats,
    }) => RecordingAnalysis(
      recording: Recording(
        activity: Activity.stairs,
        start: DateTime.utc(2026, month, 20, 16),
        channels: {
          Channel.heartRate: [
            ...averaging(beats - 20, warmUp - 60),
            ...averaging(beats, 60),
            ...averaging(170, 240),
            ...averaging(130, 180),
            ...averaging(170, 240),
          ],
        },
      ),
      split: WorkoutSplit([
        rangeOf(warmUp, warmUp + 240),
        rangeOf(warmUp + 420, warmUp + 660),
      ]),
    );

    test('mają tętno obok siebie, a koniec rozgrzewki osobno', () {
      final rows = partNumbers(
        RecordingComparison(
          workout(month: 6, warmUp: 360, beats: 140),
          workout(month: 7, warmUp: 360, beats: 134),
        ),
      );
      expect(
        [for (final row in rows) row.label],
        ['Rozgrzewka', 'Koniec rozgrzewki', 'Interwały', 'Przerwy'],
      );
      final end = _row(rows, 'Koniec rozgrzewki');
      expect((end.before, end.after, end.change), ('140', '134', '−6'));
      expect(_row(rows, 'Przerwy').after, '130');
    });

    test('w krótkiej rozgrzewce tętno nie zdąży się ustalić', () {
      final rows = partNumbers(
        RecordingComparison(
          workout(month: 6, warmUp: 150, beats: 140),
          workout(month: 7, warmUp: 360, beats: 134),
        ),
      );
      expect([for (final row in rows) row.label], isNot(contains('Koniec')));
      expect(rows.any((row) => row.label == 'Koniec rozgrzewki'), isFalse);
    });
  });
}
