import '../time_range.dart';
import 'channel.dart';
import 'recording.dart';
import 'workout_split.dart';

/// Jedna cecha ruchu: średnio, na początku i pod koniec wysiłku.
typedef TechniqueTrait = ({
  Channel channel,
  double average,
  double start,
  double end,
});

/// Technika biegu i to, jak zmienia się ze zmęczeniem.
class MovementTechnique {
  MovementTechnique._(this.traits, {required this.isAcrossIntervals});

  /// `null`, gdy to nie był bieg ani marsz albo zegarek jej nie mierzył.
  static MovementTechnique? of(Recording recording, WorkoutSplit split) {
    if (!recording.activity.hasSteps || recording.activity.isPacedByCadence) {
      return null;
    }
    final work = split.work.isEmpty ? [recording.whole] : split.work;
    final (start, end) = _edgesOf(work);
    final traits = [
      for (final channel in Channel.technique)
        ?_traitFrom(recording, channel, work, start, end),
    ];
    return traits.isEmpty
        ? null
        : MovementTechnique._(traits, isAcrossIntervals: split.hasIntervals);
  }

  final List<TechniqueTrait> traits;

  /// Czy porównuje pierwszy interwał z ostatnim, a nie pierwszą ćwiartkę
  /// ciągłego wysiłku z ostatnią.
  final bool isAcrossIntervals;

  static (TimeRange, TimeRange) _edgesOf(List<TimeRange> work) {
    if (work.length > 1) return (work.first, work.last);
    final (:from, :to) = work.single;
    final quarter = (to - from) ~/ 4;
    return ((from: from, to: from + quarter), (from: to - quarter, to: to));
  }

  static TechniqueTrait? _traitFrom(
    Recording recording,
    Channel channel,
    List<TimeRange> work,
    TimeRange start,
    TimeRange end,
  ) {
    var sum = 0.0, seconds = 0;
    for (final range in work) {
      final value = valueIn(recording, channel, range);
      if (value == null) continue;
      sum += value * range.length.inSeconds;
      seconds += range.length.inSeconds;
    }
    final (first, last) = (
      valueIn(recording, channel, start),
      valueIn(recording, channel, end),
    );
    return seconds == 0 || first == null || last == null
        ? null
        : (channel: channel, average: sum / seconds, start: first, end: last);
  }

  /// Średnia cecha ruchu we fragmencie; `null` bez pomiaru.
  ///
  /// Długość kroku wynika z prędkości i kadencji, więc da się ją policzyć,
  /// także gdy zegarek jej nie zapisał.
  static double? valueIn(
    Recording recording,
    Channel channel,
    TimeRange range,
  ) {
    final value = recording.average(channel, range);
    if (value != null || channel != Channel.stepLength) return value;
    final speed = recording.average(Channel.speed, range);
    final cadence = recording.average(Channel.cadence, range);
    return speed == null || cadence == null ? null : speed * 60 / cadence;
  }
}
