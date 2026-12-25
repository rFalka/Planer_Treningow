import '../time_range.dart';
import 'recording.dart';
import 'recording_analysis.dart';
import 'workout_split.dart';

/// Kilka zapisów na wspólnej osi czasu.
class AlignedRecordings {
  /// Nakłada [workouts] od startu albo tak, żeby pierwsze interwały zaczynały
  /// się razem. Te z krótszą rozgrzewką dostają wtedy z przodu pusty czas.
  factory AlignedRecordings(
    List<RecordingAnalysis> workouts, {
    required bool byIntervals,
  }) {
    Duration startOf(RecordingAnalysis workout) =>
        byIntervals ? workout.split.work.first.from : Duration.zero;
    final latest = workouts.map(startOf).reduce((a, b) => a > b ? a : b);
    final last = workouts.last;
    final recordings = [
      for (final workout in workouts)
        workout.recording.delayedBy(latest - startOf(workout)),
    ];
    return AlignedRecordings._(
      recordings,
      last.split.shifted(
        latest - startOf(last),
        length: recordings.last.length,
      ),
    );
  }

  AlignedRecordings._(List<Recording> recordings, this.split)
    : recordings = List.unmodifiable(recordings);

  /// Zapisy w tej samej kolejności, w jakiej je podano.
  final List<Recording> recordings;

  /// Odcinki ostatniego z nich.
  final WorkoutSplit split;

  /// Od zera do końca najdłuższego zapisu.
  TimeRange get whole => (
    from: Duration.zero,
    to: recordings
        .map((recording) => recording.length)
        .reduce((a, b) => a > b ? a : b),
  );
}
