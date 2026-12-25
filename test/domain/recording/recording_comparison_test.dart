import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/recording_analysis.dart';
import 'package:planer_treningow/domain/recording/recording_comparison.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';

import '../../recordings.dart';

/// Interwały 4 × 4 min po rozgrzewce trwającej [warmUp] sekund.
RecordingAnalysis _workout({
  int warmUp = 360,
  int count = 4,
  DateTime? start,
  Activity activity = Activity.running,
  Set<Channel> channels = const {Channel.heartRate, Channel.speed},
}) => RecordingAnalysis(
  recording: recordingOf(
    [(warmUp, 0.4), ...intervalsOf(count, 240, rest: 180), (300, 0.3)],
    start: start,
    activity: activity,
    channels: channels,
  ),
  split: WorkoutSplit([
    for (var index = 0; index < count; index++)
      rangeOf(warmUp + index * 420, warmUp + index * 420 + 240),
  ]),
);

final _june = DateTime.utc(2026, 6, 29, 16);
final _july = DateTime.utc(2026, 7, 30, 16);

void main() {
  test('zaczyna od starszego, niezależnie od kolejności otwierania', () {
    final (older, newer) = (_workout(start: _june), _workout(start: _july));
    for (final comparison in [
      RecordingComparison(older, newer),
      RecordingComparison(newer, older),
    ]) {
      expect(comparison.before, older);
      expect(comparison.after, newer);
      expect(comparison.hasOrder, isTrue);
    }
  });

  test('bez daty zostaje kolejność otwierania', () {
    // Zegarek bez daty liczy czas od 1989 roku.
    final undated = _workout(start: DateTime.utc(1990));
    final dated = _workout(start: _june);
    final comparison = RecordingComparison(dated, undated);
    expect(comparison.before, dated);
    expect(comparison.hasOrder, isFalse);
  });

  group('na wspólnej osi', () {
    test('pierwsze interwały zaczynają się razem', () {
      final short = _workout(warmUp: 300, start: _june);
      final long = _workout(warmUp: 500, start: _july);
      for (final comparison in [
        RecordingComparison(short, long),
        RecordingComparison(
          _workout(warmUp: 500, start: _june),
          _workout(warmUp: 300, start: _july),
        ),
      ]) {
        final aligned = comparison.aligned(byIntervals: true);
        expect(aligned.split.work.first.from, const Duration(seconds: 500));
        // Ten z krótszą rozgrzewką zaczyna 200 s później.
        final delays = [
          for (final recording in aligned.recordings)
            recording.valuesOf(Channel.speed).indexWhere((v) => !v.isNaN),
        ];
        expect(delays..sort(), [0, 200]);
        final [before, after] = aligned.recordings;
        expect(before.length, after.length);
        expect(aligned.whole.to, after.length);
      }
    });

    test('od startu nic się nie przesuwa', () {
      final comparison = RecordingComparison(
        _workout(warmUp: 300, start: _june),
        _workout(warmUp: 500, start: _july),
      );
      final aligned = comparison.aligned(byIntervals: false);
      expect(aligned.recordings, [
        comparison.before.recording,
        comparison.after.recording,
      ]);
      expect(aligned.whole.to, comparison.after.recording.length);
    });

    test('opóźniony zapis ma te same liczby', () {
      final recording = _workout(start: _june).recording;
      final delayed = recording.delayedBy(const Duration(seconds: 60));
      expect(delayed.length, recording.length + const Duration(minutes: 1));
      expect(delayed.average(Channel.speed), recording.average(Channel.speed));
      expect(
        delayed.average(Channel.heartRate, rangeOf(160, 260)),
        recording.average(Channel.heartRate, rangeOf(100, 200)),
      );
    });
  });

  test('porównuje tyle interwałów, ile mają oba treningi', () {
    int common(int first, int second) => RecordingComparison(
      _workout(count: first, start: _june),
      _workout(count: second, start: _july),
    ).commonIntervals;
    expect(common(4, 4), 4);
    expect(common(6, 4), 4);
    // Jeden ciągły wysiłek to nie interwały.
    expect(common(4, 1), 0);
  });

  group('wspólne kanały', () {
    List<Channel> channels(RecordingAnalysis first, RecordingAnalysis second) =>
        RecordingComparison(first, second).channels;

    test('muszą być w obu plikach', () {
      expect(
        channels(
          _workout(
            start: _june,
            channels: const {Channel.heartRate, Channel.speed, Channel.cadence},
          ),
          _workout(start: _july),
        ),
        [Channel.heartRate, Channel.speed],
      );
    });

    test('przy różnych dyscyplinach zostaje tętno', () {
      final comparison = RecordingComparison(
        _workout(start: _june),
        _workout(start: _july, activity: Activity.cycling),
      );
      expect(comparison.isSameKind, isFalse);
      expect(comparison.channels, [Channel.heartRate]);
    });

    test('bieg w terenie i na bieżni to dalej bieg', () {
      final comparison = RecordingComparison(
        _workout(start: _june),
        _workout(start: _july, activity: Activity.treadmill),
      );
      expect(comparison.isSameKind, isTrue);
      expect(comparison.channels, contains(Channel.speed));
    });
  });

  test('główna praca zależy od dyscypliny', () {
    Channel? workIn(Activity activity, Set<Channel> channels) => recordingOf(
      const [(60, 0.5)],
      activity: activity,
      channels: channels,
    ).mainWork;
    const all = {
      Channel.heartRate,
      Channel.speed,
      Channel.power,
      Channel.cadence,
    };
    expect(workIn(Activity.running, all), Channel.speed);
    expect(workIn(Activity.cycling, all), Channel.power);
    expect(workIn(Activity.rowing, all), Channel.power);
    expect(workIn(Activity.stairs, all), Channel.cadence);
    expect(
      workIn(Activity.cycling, const {Channel.heartRate, Channel.speed}),
      Channel.speed,
    );
    expect(
      workIn(Activity.running, const {Channel.power}),
      Channel.power,
      reason: 'czujnik mocy bez GPS',
    );
    expect(workIn(Activity.other, const {Channel.heartRate}), isNull);
  });

  test('daty z zapisu zostają prawdziwe po opóźnieniu', () {
    final recording = _workout(start: _june).recording;
    final delayed = recording.delayedBy(const Duration(seconds: 60));
    expect(delayed.start.add(const Duration(seconds: 60)), recording.start);
    expect(Recording.isDate(delayed.start), isTrue);
  });
}
