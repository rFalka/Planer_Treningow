import 'completed_workout.dart';
import 'plan_schedule.dart';
import 'training_plan.dart';
import 'training_week.dart';

/// Ostatnie tygodnie planu bez żadnego treningu, np. przez chorobę.
///
/// Aplikacja pyta wtedy, czy je powtórzyć, czy przejść dalej. Odpowiedź
/// zmienia tylko [PlanSchedule], a nie sam plan.
class IdleWeeks {
  const IdleWeeks._(this._plan, this.weeks, this._current);

  /// Tygodnie do wyjaśnienia w planie [plan], gdy dziś jest [now]; `null`,
  /// gdy nie ma o co pytać.
  ///
  /// Liczą się tylko tygodnie tuż przed bieżącym. Kto w tym tygodniu już
  /// trenował, ten poszedł dalej, więc pytania nie ma.
  static IdleWeeks? of(
    TrainingPlan plan,
    Iterable<CompletedWorkout> history,
    DateTime now,
  ) {
    final schedule = plan.schedule;
    if (!plan.hasWeeks || schedule == null) return null;
    final trained = {
      for (final workout in history)
        if (plan.isSourceOf(workout)) TrainingWeek.of(workout.startedAt),
    };
    final current = TrainingWeek.of(now);
    if (trained.contains(current)) return null;
    final idle = <TrainingWeek>[];
    for (
      var week = current.previous;
      !week.isBefore(schedule.start);
      week = week.previous
    ) {
      if (trained.contains(week) ||
          schedule.repeated.contains(week) ||
          schedule.passed.contains(week)) {
        break;
      }
      final planned = plan.weekIn(week);
      // Tydzień po końcu planu albo bez treningów nie jest opuszczony.
      if (planned == null || !planned.workouts.any((item) => item.canStart)) {
        continue;
      }
      idle.add(week);
    }
    return idle.isEmpty
        ? null
        : IdleWeeks._(plan, List.unmodifiable(idle.reversed), current);
  }

  final TrainingPlan _plan;
  final TrainingWeek _current;

  /// Tygodnie kalendarza bez treningu, od najwcześniejszego.
  final List<TrainingWeek> weeks;

  PlanSchedule get _schedule => _plan.schedule!;

  /// Pierwszy i ostatni opuszczony tydzień planu.
  int get first => _schedule.numberIn(weeks.first);
  int get last => _schedule.numberIn(weeks.last);

  /// Tydzień planu, do którego prowadzi przejście dalej; `null`, gdy to był
  /// koniec planu.
  int? get next => last < _plan.weekCount ? last + 1 : null;

  /// O ile tygodni powtórzenie przesuwa resztę planu.
  int get shift => _missed.length;

  /// Plan, w którym bieżący tydzień to pierwszy z opuszczonych. Reszta planu
  /// i testy z jego tygodni przesuwają się, a testy ze stałą datą nie.
  TrainingPlan repeat() =>
      _plan.copyWith(schedule: () => _schedule.withRepeated(_missed));

  /// Plan idący dalej według kalendarza.
  TrainingPlan moveOn() =>
      _plan.copyWith(schedule: () => _schedule.withPassed(_missed));

  /// Wszystkie tygodnie od pierwszego opuszczonego do bieżącego, także te po
  /// końcu planu.
  Iterable<TrainingWeek> get _missed sync* {
    for (var week = weeks.first; week.isBefore(_current); week = week.next) {
      yield week;
    }
  }
}
