import 'dart:math' as math;

import '../language.dart';
import '../time_range.dart';
import 'aligned_recordings.dart';
import 'channel.dart';
import 'recording.dart';
import 'recording_analysis.dart';
import 'workout_split.dart';

/// Tętno z kilku treningów tego samego typu na jednej osi czasu.
///
/// Podklasy różnią się tym, co kładą na osi: całe treningi albo jeden typowy
/// interwał z każdego.
sealed class HeartRateOverlay {
  HeartRateOverlay._({
    required List<RecordingAnalysis> workouts,
    required List<List<double>> beats,
    required this.split,
  }) : workouts = List.unmodifiable(workouts),
       beats = List.unmodifiable(beats);

  /// Wszystkie sposoby, które mają sens dla [workouts]; puste, gdy tętno
  /// zmierzono w mniej niż dwóch.
  static List<HeartRateOverlay> of(Iterable<RecordingAnalysis> workouts) {
    final measured = [
      for (final workout in workouts)
        if (workout.recording.has(Channel.heartRate)) workout,
    ];
    return measured.length < 2
        ? const []
        : [
            WholeWorkouts(measured),
            if (measured.every(AverageIntervals.fits))
              AverageIntervals(measured),
          ];
  }

  /// Treningi z pomiarem tętna, w podanej kolejności.
  final List<RecordingAnalysis> workouts;

  /// Tętno każdego z [workouts] w kolejnych sekundach od zera na osi, z
  /// [Recording.missing] tam, gdzie nic nie zmierzono.
  final List<List<double>> beats;

  /// Odcinki wysiłku na tej osi.
  final WorkoutSplit split;

  String get name;

  /// Co jest na wykresie i co na nim znaczy tło.
  String get note;

  /// Chwila na osi, np. „12:30” albo „1:45 od początku interwału”. [clock]
  /// zapisuje czas.
  String describe(Duration moment, String Function(Duration time) clock);

  TimeRange get whole => (
    from: Duration.zero,
    to: Duration(seconds: beats.map((line) => line.length).reduce(math.max)),
  );

  /// Tętno w treningu numer [index]; `null` bez pomiaru.
  double? beatsAt(int index, Duration moment) =>
      switch (beats[index].elementAtOrNull(moment.inSeconds)) {
        final value? when !value.isNaN => value,
        _ => null,
      };
}

/// Całe treningi, od wspólnego początku pierwszego interwału, a bez
/// interwałów od startu.
class WholeWorkouts extends HeartRateOverlay {
  factory WholeWorkouts(List<RecordingAnalysis> workouts) =>
      WholeWorkouts._over(
        workouts,
        AlignedRecordings(
          workouts,
          byIntervals: workouts.every((workout) => workout.split.hasIntervals),
        ),
      );

  WholeWorkouts._over(List<RecordingAnalysis> workouts, AlignedRecordings all)
    : super._(
        workouts: workouts,
        beats: [
          for (final recording in all.recordings)
            recording.valuesOf(Channel.heartRate),
        ],
        split: all.split,
      );

  @override
  String get name => tr('Cały trening', 'Whole workout');

  @override
  String get note => split.hasIntervals
      ? tr(
          'Pierwsze interwały zaczynają się razem. Szare tło to interwały '
              'ostatniego treningu.',
          'The first intervals start together. The grey background is the '
              'intervals of the last workout.',
        )
      : tr(
          'Wszystkie treningi zaczynają się razem.',
          'All the workouts start together.',
        );

  @override
  String describe(Duration moment, String Function(Duration time) clock) =>
      clock(moment);
}

/// Z każdego treningu jeden interwał z przerwą po nim: średnia ze wszystkich,
/// sekunda po sekundzie.
///
/// Cały trening ma na telefonie kilka sekund na piksel, a linie z kilku
/// tygodni zlewają się. Tu widać, jak szybko tętno rośnie, dokąd dochodzi
/// i jak spada.
class AverageIntervals extends HeartRateOverlay {
  factory AverageIntervals(List<RecordingAnalysis> workouts) =>
      AverageIntervals._lasting(
        _shortest([for (final workout in workouts) ...workout.split.work]),
        workouts,
      );

  /// Wysiłek kończy się na osi po [work] u wszystkich, więc spadki tętna też
  /// zaczynają się razem.
  AverageIntervals._lasting(Duration work, List<RecordingAnalysis> workouts)
    : super._(
        workouts: workouts,
        beats: [for (final workout in workouts) _averageOf(workout, work)],
        split: WorkoutSplit([(from: Duration.zero, to: work)]),
      );

  /// Czy interwały z [workout] są podobnej długości. Średnia z minutowych
  /// i czterominutowych nie przypominałaby żadnego z nich.
  static bool fits(RecordingAnalysis workout) {
    if (!workout.split.hasIntervals) return false;
    final work = workout.split.work;
    final longest = work
        .map((range) => range.length)
        .reduce((a, b) => a > b ? a : b);
    return longest <= _shortest(work) * _mostDifferent;
  }

  /// Tyle razy najdłuższy interwał może być dłuższy od najkrótszego. Gdy
  /// granic szuka program, pierwszy bywa o minutę za długi, bo zaczyna się
  /// jeszcze w rozgrzewce.
  static const _mostDifferent = 1.5;

  static Duration _shortest(Iterable<TimeRange> ranges) =>
      ranges.map((range) => range.length).reduce((a, b) => a < b ? a : b);

  /// Pierwsze [effort] liczy się od początku każdego interwału, a przerwa od
  /// jego końca. Dzięki temu kilka sekund różnicy między interwałami nie
  /// rozmywa spadku tętna.
  ///
  /// Ostatni interwał liczy się, gdy zapis trwał po nim tak długo jak
  /// najkrótsza przerwa. Inaczej w połowie wykresu ubyłoby jednego interwału
  /// i linia skoczyłaby bez powodu.
  static List<double> _averageOf(RecordingAnalysis workout, Duration effort) {
    final work = workout.split.work;
    final beats = workout.recording.valuesOf(Channel.heartRate);
    final rest = _shortest([
      for (var index = 0; index + 1 < work.length; index++)
        workout.split.restAfter(index)!,
    ]);
    final counted = [
      for (final range in work)
        if (range.to + rest <= workout.recording.length) range,
    ];
    List<double> averages(
      Duration length,
      Duration Function(TimeRange range) startOf,
    ) => [
      for (var second = 0; second < length.inSeconds; second++)
        _meanOf([
          for (final range in counted)
            ?beats.elementAtOrNull(startOf(range).inSeconds + second),
        ]),
    ];
    return [
      ...averages(effort, (range) => range.from),
      ...averages(rest, (range) => range.to),
    ];
  }

  static double _meanOf(List<double> values) {
    final measured = values.where((value) => !value.isNaN);
    return measured.isEmpty
        ? Recording.missing
        : measured.reduce((a, b) => a + b) / measured.length;
  }

  @override
  String get name => tr('Średni interwał', 'Average interval');

  @override
  String get note => tr(
    'Średnia ze wszystkich interwałów treningu i przerw po nich. Szare tło to '
        'wysiłek.',
    'The average of all the intervals of a workout and the recoveries after '
        'them. The grey background is the work.',
  );

  @override
  String describe(Duration moment, String Function(Duration time) clock) => tr(
    '${clock(moment)} od początku interwału',
    '${clock(moment)} from the start of the interval',
  );
}
