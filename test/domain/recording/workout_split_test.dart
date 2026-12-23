import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/heart_rate_analysis.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';

import '../../recordings.dart';

void main() {
  final split = WorkoutSplit([rangeOf(400, 600), rangeOf(100, 300)]);

  test('odcinki są po kolei, a przerwa jest między nimi', () {
    expect(secondsOf(split.work), [(100, 300), (400, 600)]);
    expect(split.restAfter(0), rangeOf(300, 400));
    expect(split.restAfter(1), isNull);
    expect(split.hasIntervals, isTrue);
  });

  group('dodany odcinek', () {
    test('zastępuje to, na co nachodzi', () {
      expect(secondsOf(split.adding(rangeOf(250, 450)).work), [
        (100, 250),
        (250, 450),
        (450, 600),
      ]);
    });

    test('może objąć cały inny', () {
      expect(secondsOf(split.adding(rangeOf(50, 350)).work), [
        (50, 350),
        (400, 600),
      ]);
    });

    test('wewnątrz innego dzieli go na dwa', () {
      expect(secondsOf(split.adding(rangeOf(150, 200)).work), [
        (100, 150),
        (150, 200),
        (200, 300),
        (400, 600),
      ]);
    });
  });

  test('usunięty odcinek znika', () {
    expect(secondsOf(split.without(0).work), [(400, 600)]);
  });

  test('po przycięciu zapisu odcinki liczą się od nowego początku', () {
    expect(secondsOf(split.cut(rangeOf(200, 500)).work), [
      (0, 100),
      (200, 300),
    ]);
    expect(split.cut(rangeOf(310, 390)).work, isEmpty);
  });

  test('przesunięcie nie wychodzi poza zapis', () {
    const length = Duration(seconds: 620);
    expect(
      secondsOf(
        split.shifted(const Duration(seconds: 50), length: length).work,
      ),
      [(150, 350), (450, 620)],
    );
    expect(
      secondsOf(
        split.shifted(const Duration(seconds: -350), length: length).work,
      ),
      [(50, 250)],
      reason: 'pierwszy odcinek wypadł przed początek zapisu',
    );
  });

  group('jako protokół', () {
    final recording = recordingOf([
      (430, 0.5),
      ...intervalsOf(4, 240, rest: 180),
      (300, 0.4),
    ]);

    test('ma rozgrzewkę, interwały, przerwy i rozchodzenie', () {
      final split = WorkoutSplit([
        for (var index = 0; index < 4; index++)
          rangeOf(430 + index * 420, 670 + index * 420),
      ]);
      final entry = split.entryFrom(recording);
      expect(
        entry.exercise.protocol.toString(),
        '7 min 10 s | 4-4-4-4 min, 3 min recovery | 5 min',
      );
      final analysis = HeartRateAnalysis.of(
        entry,
        zones: HeartRateZones.fromMax(200),
      )!;
      expect(analysis.length, recording.length);
      expect(analysis.intervals, hasLength(4));
      expect(analysis.intervals.first.start, const Duration(seconds: 430));
      expect(analysis.dropTime, const Duration(minutes: 1));
      expect(analysis.intervals.first.drop, greaterThan(15));
      expect(analysis.drift, isNotNull);
    });

    test('drobne różnice długości nie robią z interwałów piramidy', () {
      final split = WorkoutSplit([
        rangeOf(430, 668),
        rangeOf(852, 1090),
        rangeOf(1272, 1498),
      ]);
      final steps = split.entryFrom(recording).exercise.protocol.steps;
      expect(
        {
          for (final step in steps)
            if (step.interval > 0) '${step.length}',
        },
        {'4 min'},
      );
    });

    test('prawdziwa piramida nią zostaje', () {
      final split = WorkoutSplit([
        rangeOf(100, 160),
        rangeOf(250, 370),
        rangeOf(460, 641),
      ]);
      expect(
        [
          for (final step in split.entryFrom(recording).exercise.protocol.steps)
            if (step.interval > 0) step.length.duration!.inSeconds,
        ],
        [60, 120, 180],
      );
    });

    test('bez odcinków cały zapis to jeden wysiłek', () {
      final entry = WorkoutSplit(const []).entryFrom(recording);
      expect(entry.result.laps, hasLength(1));
      expect(entry.workTime, recording.length);
    });
  });
}
