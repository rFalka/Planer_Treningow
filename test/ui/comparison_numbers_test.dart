import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/recording_analysis.dart';
import 'package:planer_treningow/domain/recording/recording_comparison.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';
import 'package:planer_treningow/ui/recording/comparison_numbers.dart';
import 'package:planer_treningow/ui/widgets/comparison_table.dart';

import '../recordings.dart';

/// Cztery interwały po 4 min z równą pracą [work] i tętnem [beats].
RecordingAnalysis _intervals({
  required int month,
  required double work,
  required double beats,
  Channel channel = Channel.speed,
  Activity activity = Activity.running,
}) {
  const interval = 240, rest = 180;
  var meters = 0.0;
  final output = [
    for (var index = 0; index < 4; index++) ...[
      ...List.filled(interval, work),
      ...List.filled(rest, work / 2),
    ],
  ];
  return RecordingAnalysis(
    zones: HeartRateZones.fromMax(200),
    recording: Recording(
      activity: activity,
      start: DateTime.utc(2026, month, 20, 16),
      channels: {
        channel: output,
        if (channel == Channel.speed)
          // Droga do początku każdej sekundy.
          Channel.distance: [
            for (final speed in output) (meters += speed) - speed,
          ],
        Channel.heartRate: [
          for (var index = 0; index < 4; index++) ...[
            ..._averaging(beats, interval),
            ..._averaging(beats - 40, rest),
          ],
        ],
      },
    ),
    split: WorkoutSplit([
      for (var index = 0; index < 4; index++)
        rangeOf(index * 420, index * 420 + interval),
    ]),
  );
}

/// Całkowite uderzenia, których średnia to [beats], np. 170 i 171 na zmianę.
List<double> _averaging(double beats, int seconds) => [
  for (var second = 0; second < seconds; second++)
    beats.floorToDouble() +
        (second % 10 < ((beats - beats.floor()) * 10).round() ? 1 : 0),
];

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

    test('przy innej pracy ostrzega przed pochopną oceną', () {
      expect(
        describeComparison(runs(before: 4, after: 4.4)),
        allOf(contains('10% więcej pracy'), contains('rośnie sama')),
      );
      expect(
        describeComparison(runs(before: 4, after: 3.6)),
        contains('porównuj ostrożnie'),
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
            ..._averaging(beats - 20, warmUp - 60),
            ..._averaging(beats, 60),
            ..._averaging(170, 240),
            ..._averaging(130, 180),
            ..._averaging(170, 240),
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
