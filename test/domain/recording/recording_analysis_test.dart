import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/recording_analysis.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';

import '../../recordings.dart';

void main() {
  /// Dwa odcinki po 4 min, w których tętno dochodzi do 170 dopiero w ostatniej
  /// minucie.
  final rising = Recording(
    activity: Activity.running,
    start: DateTime.utc(2026, 12, 21, 17),
    channels: {
      Channel.speed: [
        for (var index = 0; index < 2; index++) ...[
          ...List.filled(240, 4.0),
          ...List.filled(180, 2.0),
        ],
      ],
      Channel.heartRate: [
        for (var index = 0; index < 2; index++) ...[
          ...List.filled(180, 150.0),
          ...List.filled(60, 170.0),
          ...List.filled(180, 120.0),
        ],
      ],
    },
  );
  final intervals = RecordingAnalysis(
    recording: rising,
    split: WorkoutSplit([rangeOf(0, 240), rangeOf(420, 660)]),
  );

  test('średnie tętno jest takie samo nad wykresem i pod nim', () {
    // Co drugą sekundę bez pomiaru, a średnia tuż pod połówką.
    final recording = Recording.fromSamples([
      for (var index = 0; index < 600; index++)
        (
          time: DateTime.utc(2026, 12, 21, 17, 0, index * 2),
          values: {Channel.heartRate: 178.0 + index % 2 - (index < 24 ? 1 : 0)},
        ),
    ]);
    final analysis = RecordingAnalysis(
      recording: recording,
      split: WorkoutSplit(const []),
    );
    final above = recording.average(Channel.heartRate)!;
    final below = analysis.heartRate!.rangeBetween(
      Duration.zero,
      recording.whole.to,
    )!;
    expect(above, closeTo(178.46, 0.02));
    expect(below.average, above);
  });

  test('tętno wysiłku w interwałach jest z ich końcówek', () {
    expect(intervals.effortBeats, closeTo(170, 0.01));
    expect(intervals.heartRate!.workAverage, closeTo(155, 0.01));
  });

  test('a w ciągłym wysiłku średnie', () {
    final whole = RecordingAnalysis(
      recording: rising,
      split: WorkoutSplit([rangeOf(0, 240)]),
    );
    expect(whole.effortBeats, closeTo(155, 0.01));
  });

  group('przeliczone na inną pracę', () {
    test('rośnie razem z nią, licząc od spoczynkowego', () {
      expect(intervals.beatsAt(4), closeTo(170, 0.01));
      expect(intervals.beatsAt(4.4), closeTo(60 + 110 * 1.1, 0.01));
      expect(intervals.beatsAt(3.6), closeTo(60 + 110 * 0.9, 0.01));
    });

    test('przy dużej różnicy byłoby zgadywaniem', () {
      expect(intervals.beatsAt(5), isNull);
      expect(intervals.beatsAt(3), isNull);
    });

    test('bez pomiaru pracy go nie ma', () {
      final beatsOnly = RecordingAnalysis(
        recording: Recording(
          activity: Activity.other,
          start: DateTime.utc(2026, 12, 21, 17),
          channels: {Channel.heartRate: List.filled(1200, 150.0)},
        ),
        split: WorkoutSplit(const []),
      );
      expect(beatsOnly.effortBeats, closeTo(150, 0.01));
      expect(beatsOnly.beatsAt(4), isNull);
    });
  });
}
