import 'dart:math' as math;

import 'completed_workout.dart';
import 'result_sharing.dart';
import 'skipped_workout.dart';
import 'training_week.dart';
import 'week_results.dart';
import 'workout.dart';

/// Wyniki z planów jednego trenera, ułożone w tygodnie: co zrobiono, czego
/// zabrakło i czego trener jeszcze nie dostał.
///
/// Tydzień jest gotowy do wysłania po ostatnim przewidzianym w nim treningu,
/// a jeśli podopieczny go nie zrobił, gdy minie jego dzień. Trening bez dnia
/// w planie można zrobić do niedzieli.
class TrainerResults {
  TrainerResults._(
    this.trainer,
    this._plans,
    Iterable<CompletedWorkout> workouts,
    this._sharing,
  ) : _workouts = workouts.toList()
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  /// Dzieli plany i treningi z [history] między trenerów. Jednego trenera
  /// poznaje się po podpisie, więc podopieczny wysyła jedną wiadomość, nawet
  /// gdy ma od niego dwa plany.
  static List<TrainerResults> of(
    Iterable<TrainingPlan> plans,
    Iterable<CompletedWorkout> history,
    ResultSharing sharing,
  ) {
    final received = {
      for (final plan in plans)
        if (plan.source case final source?) source.originId: plan,
    };
    final groups =
        <String, ({List<TrainingPlan> plans, List<CompletedWorkout> done})>{};
    ({List<TrainingPlan> plans, List<CompletedWorkout> done}) groupOf(
      String trainer,
    ) => groups.putIfAbsent(trainer.trim(), () => (plans: [], done: []));

    for (final plan in received.values) {
      groupOf(plan.source!.author).plans.add(plan);
    }
    for (final workout in history) {
      if (workout.assigned case final assigned?) {
        // Trener mógł zmienić podpis w nowej wersji planu.
        final plan = received[assigned.planId];
        groupOf(plan?.source?.author ?? assigned.trainer).done.add(workout);
      }
    }
    return [
      for (final MapEntry(key: trainer, value: group) in groups.entries)
        TrainerResults._(trainer, group.plans, group.done, sharing),
    ];
  }

  /// Po tylu tygodniach bez treningu z rzędu aplikacja przestaje pytać
  /// o powody.
  static const maxIdleWeeks = 4;

  /// Podpis trenera; pusty, gdy się nie podpisał.
  final String trainer;

  final List<TrainingPlan> _plans;

  /// Treningi z planów trenera, od najstarszego.
  final List<CompletedWorkout> _workouts;
  final ResultSharing _sharing;

  /// Czy jeden z tych planów to plan [planId] (identyfikator u trenera).
  bool includesPlan(String? planId) => planIds.contains(planId);

  /// Identyfikatory planów u trenera, także tych, które podopieczny już
  /// usunął.
  Set<String> get planIds => {
    for (final plan in _plans) ?plan.source?.originId,
    for (final workout in _workouts) ?workout.assigned?.planId,
  };

  /// Wszystkie tygodnie od pierwszego treningu do [now], od najstarszego.
  List<WeekResults> weeksAt(DateTime now) =>
      [for (final week in _weeksUntil(now)) week.resultsAt(now, _sharing)]
          .where((results) => results.planned > 0)
          .toList();

  /// Tygodnie, które w chwili [now] pora wysłać.
  List<WeekResults> readyAt(DateTime now) => _pending(now, onlyReady: true);

  /// Wszystko, czego trener nie dostał, także z tygodnia, który jeszcze trwa.
  List<WeekResults> unsentAt(DateTime now) => _pending(now, onlyReady: false);

  List<WeekResults> _pending(DateTime now, {required bool onlyReady}) => [
    for (final week in _weeksUntil(now))
      if (!week.wasSent(_sharing) && (!onlyReady || week.isOverAt(now)))
        week.resultsAt(now, _sharing),
  ].where((results) => results.planned > 0).toList();

  /// Znacznik wysyłki wyników do tygodnia [week], w stanie z chwili [at].
  SentMark markOf(TrainingWeek week, {required DateTime at}) => SentMark(
    week: week,
    at: at,
    isWhole: _weeksUntil(at)
        .every((planned) => planned.week != week || planned.isOverAt(at)),
  );

  List<_PlannedWeek> _weeksUntil(DateTime now) {
    if (_workouts.isEmpty) return const [];
    final current = TrainingWeek.of(now);
    final byWeek = <TrainingWeek, List<CompletedWorkout>>{};
    for (final workout in _workouts) {
      (byWeek[TrainingWeek.of(workout.startedAt)] ??= []).add(workout);
    }
    final weeks = <_PlannedWeek>[];
    final before = <CompletedWorkout>[];
    // Tydzień bez treningu należy do planów ćwiczonych przed nim.
    var active = const <TrainingPlan>[];
    var idle = 0;
    for (
      var week = TrainingWeek.of(_workouts.first.startedAt);
      !week.isAfter(current);
      week = week.next
    ) {
      final done = byWeek[week] ?? const [];
      if (done.isEmpty) {
        idle++;
      } else {
        idle = 0;
        active = [
          for (final plan in _plans)
            if (done.any((workout) => _isFrom(plan, workout))) plan,
        ];
      }
      if (idle <= maxIdleWeeks) {
        weeks.add(
          _PlannedWeek(
            week: week,
            plans: active,
            done: done,
            before: [...before],
          ),
        );
      }
      before.addAll(done);
    }
    return weeks;
  }
}

bool _isFrom(TrainingPlan plan, CompletedWorkout workout) =>
    plan.source != null && workout.assigned?.planId == plan.source!.originId;

/// Tydzień z tym, co przewidują ćwiczone w nim plany.
class _PlannedWeek {
  _PlannedWeek({
    required this.week,
    required this.plans,
    required this.done,
    required this.before,
  });

  final TrainingWeek week;
  final List<TrainingPlan> plans;
  final List<CompletedWorkout> done;

  /// Treningi z wcześniejszych tygodni.
  final List<CompletedWorkout> before;

  /// Czy w dniu [now] nie zostało już nic do zrobienia.
  bool isOverAt(DateTime now) => plans.every((plan) => _isOver(plan, now));

  /// Czy trener dostał ten tydzień w całości.
  bool wasSent(ResultSharing sharing) =>
      done.every(sharing.wasSent) &&
      plans.every(
        (plan) => sharing.sent[plan.source!.originId]?.closes(week) ?? false,
      );

  WeekResults resultsAt(DateTime now, ResultSharing sharing) => WeekResults(
    week: week,
    isOver: isOverAt(now),
    done: done,
    skipped: [
      for (final plan in plans)
        for (final session in _left(plan))
          if (_isOver(plan, now) || _hasPassed(session, now))
            sharing.explained(
              SkippedWorkout(
                week: week,
                planId: plan.source!.originId,
                workoutName: session.name,
              ),
            ),
    ],
  );

  bool _isOver(TrainingPlan plan, DateTime now) {
    final sessions = _sessions(plan);
    final lastDay = sessions.isEmpty
        ? week.sunday
        : sessions
              .map((session) => session.day)
              .reduce((a, b) => b.isAfter(a) ? b : a);
    final today = _dayOf(now);
    if (today.isAfter(lastDay)) return true;
    final left = _left(plan);
    if (left.isEmpty) {
      if (sessions.any((session) => !session.isFlexible)) return true;
      // Plan bez dni ćwiczy się czasem częściej, niż ma treningów, np. A i B
      // trzy razy w tygodniu. Poznaje się to po poprzednim tygodniu.
      return _countIn(plan, week) >= math.max(1, _countIn(plan, week.previous));
    }
    return today == lastDay &&
        left.every((session) => session.day.isBefore(lastDay));
  }

  static bool _hasPassed(PlannedSession session, DateTime now) =>
      !session.isFlexible && session.day.isBefore(_dayOf(now));

  static DateTime _dayOf(DateTime moment) =>
      DateTime(moment.year, moment.month, moment.day);

  /// Co plan przewiduje w tym tygodniu. Treningu, którego nigdy nie zrobiono,
  /// nie wymaga się do dnia, w którym trener wysłał obecną wersję planu
  /// (włącznie): mogło go wtedy nie być.
  List<PlannedSession> _sessions(TrainingPlan plan) {
    final sentOn = _dayOf(plan.source!.sharedAt);
    final known = {
      for (final workout in [...before, ...done])
        if (_isFrom(plan, workout)) workout.assigned!.workoutName,
    };
    return [
      for (final session in plan.sessionsIn(week))
        if (known.contains(session.name) || session.day.isAfter(sentOn))
          session,
    ];
  }

  /// Przewidziane treningi, których nie zrobiono.
  List<PlannedSession> _left(TrainingPlan plan) {
    final names = [
      for (final workout in done)
        if (_isFrom(plan, workout)) workout.assigned!.workoutName,
    ];
    return [
      for (final session in _sessions(plan))
        if (!names.remove(session.name)) session,
    ];
  }

  int _countIn(TrainingPlan plan, TrainingWeek week) => [...before, ...done]
      .where(
        (workout) => _isFrom(plan, workout) && week.contains(workout.startedAt),
      )
      .length;
}
