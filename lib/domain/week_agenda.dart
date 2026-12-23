import 'completed_workout.dart';
import 'training_plan.dart';
import 'training_week.dart';
import 'weekday.dart';
import 'workout.dart';

/// Trening na liście: czy jest na dziś i czy w tym tygodniu już był.
class AgendaItem {
  const AgendaItem({required this.workout, this.isToday = false, this.doneAt});

  final Workout workout;

  /// Przewidziany na dziś i jeszcze nie zrobiony.
  final bool isToday;

  /// Kiedy zrobiono go w tym tygodniu; `null`, gdy jeszcze nie.
  final DateTime? doneAt;

  bool get isDone => doneAt != null;
}

/// Treningi planu na bieżący tydzień. Dzisiejsze stoją na górze, a reszta
/// w kolejności z planu. Dzień niczego nie blokuje: każdy trening można
/// zrobić, kiedy się chce.
List<AgendaItem> weekAgenda(
  TrainingPlan plan,
  Iterable<CompletedWorkout> history,
  DateTime now,
) {
  final week = TrainingWeek.of(now);
  final doneAt = <String, DateTime>{};
  for (final workout in history) {
    if (!plan.isSourceOf(workout) || !week.contains(workout.startedAt)) {
      continue;
    }
    final name = workout.origin!.workoutName;
    final known = doneAt[name];
    if (known == null || known.isBefore(workout.startedAt)) {
      doneAt[name] = workout.startedAt;
    }
  }
  // Przed startem planu nie ma dzisiejszych treningów.
  final isRunning = switch (plan.stageAt(now)) {
    PlanStage.open || PlanStage.unscheduled || PlanStage.running => true,
    PlanStage.upcoming || PlanStage.finished => false,
  };
  final today = Weekday.values[now.weekday - 1];
  final items = [
    for (final workout in plan.workoutsAt(now))
      AgendaItem(
        workout: workout,
        isToday:
            isRunning && workout.day == today && doneAt[workout.name] == null,
        doneAt: doneAt[workout.name],
      ),
  ];
  return [
    ...items.where((item) => item.isToday),
    ...items.where((item) => !item.isToday),
  ];
}
