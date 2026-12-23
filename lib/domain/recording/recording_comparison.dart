import 'dart:math' as math;

import '../time_range.dart';
import 'channel.dart';
import 'recording.dart';
import 'recording_analysis.dart';
import 'workout_split.dart';

/// Oba zapisy na wspólnej osi czasu; [split] to odcinki późniejszego.
typedef AlignedRecordings = ({
  Recording before,
  Recording after,
  WorkoutSplit split,
  TimeRange whole,
});

/// Dwa treningi obok siebie, np. ten sam protokół sprzed miesiąca i z dziś.
class RecordingComparison {
  /// Zaczyna od starszego, żeby różnica mówiła, co się zmieniło z czasem.
  /// Gdy któryś plik nie ma daty, zostaje podana kolejność.
  factory RecordingComparison(
    RecordingAnalysis first,
    RecordingAnalysis second,
  ) {
    final (a, b) = (first.recording, second.recording);
    return a.hasDate && b.hasDate && b.start.isBefore(a.start)
        ? RecordingComparison._(second, first)
        : RecordingComparison._(first, second);
  }

  RecordingComparison._(this.before, this.after);

  final RecordingAnalysis before;
  final RecordingAnalysis after;

  /// Czy wiadomo, który trening był wcześniej.
  bool get hasOrder =>
      before.recording.hasDate &&
      after.recording.hasDate &&
      before.recording.start != after.recording.start;

  /// Czy praca w obu znaczy to samo. Bieg z rowerem da się porównać tylko po
  /// tętnie.
  bool get isSameKind =>
      after.recording.activity.isLike(before.recording.activity);

  /// Kanały, które mają oba zapisy.
  List<Channel> get channels => [
    for (final channel in after.recording.charted)
      if (before.recording.charted.contains(channel) &&
          channel != Channel.altitude &&
          (isSameKind ||
              channel == Channel.heartRate ||
              channel == Channel.breathing))
        channel,
  ];

  /// Ile interwałów da się porównać jeden do jednego; 0, gdy któryś trening
  /// ich nie ma.
  int get commonIntervals =>
      before.split.hasIntervals && after.split.hasIntervals
      ? math.min(before.split.work.length, after.split.work.length)
      : 0;

  /// Zapisy nałożone na siebie od startu albo tak, żeby pierwsze interwały
  /// zaczynały się razem. Ten z krótszą rozgrzewką dostaje wtedy z przodu
  /// pusty czas.
  AlignedRecordings aligned({required bool byIntervals}) {
    var (delayBefore, delayAfter) = (Duration.zero, Duration.zero);
    if (byIntervals && commonIntervals > 0) {
      final gap = after.split.work.first.from - before.split.work.first.from;
      gap.isNegative ? delayAfter = -gap : delayBefore = gap;
    }
    final (earlier, later) = (
      before.recording.delayedBy(delayBefore),
      after.recording.delayedBy(delayAfter),
    );
    return (
      before: earlier,
      after: later,
      split: after.split.shifted(delayAfter, length: later.length),
      whole: (
        from: Duration.zero,
        to: earlier.length > later.length ? earlier.length : later.length,
      ),
    );
  }
}
