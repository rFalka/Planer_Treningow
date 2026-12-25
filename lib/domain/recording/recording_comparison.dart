import 'dart:math' as math;

import 'aligned_recordings.dart';
import 'channel.dart';
import 'recording_analysis.dart';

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

  /// Oba zapisy na wspólnej osi, najpierw starszy.
  AlignedRecordings aligned({required bool byIntervals}) => AlignedRecordings([
    before,
    after,
  ], byIntervals: byIntervals && commonIntervals > 0);
}
