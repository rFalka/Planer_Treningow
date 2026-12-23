import 'completed_workout.dart';
import 'skipped_workout.dart';
import 'training_week.dart';

/// Jeden tydzień z planów trenera: zrobione treningi i te, których zabrakło.
/// To samo widzi podopieczny przed wysłaniem i trener po otrzymaniu.
class WeekResults {
  WeekResults({
    required this.week,
    required Iterable<CompletedWorkout> done,
    Iterable<SkippedWorkout> skipped = const [],
    this.isOver = true,
  }) : done = List.unmodifiable(
         done.toList()..sort((a, b) => a.startedAt.compareTo(b.startedAt)),
       ),
       skipped = List.unmodifiable(skipped);

  /// Dzieli treningi na tygodnie, od najnowszego.
  static List<WeekResults> split(
    Iterable<CompletedWorkout> done,
    Iterable<SkippedWorkout> skipped,
  ) {
    final weeks = {
      for (final workout in done) TrainingWeek.of(workout.startedAt),
      for (final workout in skipped) workout.week,
    }.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final week in weeks)
        WeekResults(
          week: week,
          done: done.where((workout) => week.contains(workout.startedAt)),
          skipped: skipped.where((workout) => workout.week == week),
        ),
    ];
  }

  final TrainingWeek week;

  /// Zrobione treningi, od pierwszego w tygodniu.
  final List<CompletedWorkout> done;

  /// Opuszczone treningi, w kolejności z planu.
  final List<SkippedWorkout> skipped;

  /// Czy nie ma już w tym tygodniu nic do zrobienia.
  final bool isOver;

  /// Ile treningów miało być.
  int get planned => done.length + skipped.length;

  /// Czy przez cały tydzień nie było treningu.
  bool get isIdle => done.isEmpty;
}
