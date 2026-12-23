import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import '../domain/completed_workout.dart';
import '../domain/result_sharing.dart';
import '../domain/trainer_results.dart';
import '../domain/workout.dart';
import 'text_sharing.dart';

/// Plany i historia, z których powstają wyniki dla trenera.
typedef ResultsSource = ({
  List<TrainingPlan> plans,
  List<CompletedWorkout> history,
});

/// Wszystko, czego trzeba do wysłania wyników trenerowi: skąd je wziąć i czym
/// wysłać.
class ResultsOutbox {
  const ResultsOutbox({
    required this.plans,
    required this.history,
    required this.sharing,
  });

  final PlanRepository plans;
  final HistoryRepository history;
  final TextSharing sharing;

  Future<ResultsSource> load() async =>
      (plans: await plans.loadAll(), history: await history.loadAll());
}

extension ResultsSourceTrainers on ResultsSource {
  /// Wyniki z planów trenera, od którego jest plan [planId]; `null`, gdy
  /// takiego planu ani treningów z niego nie ma.
  TrainerResults? forPlan(String planId, ResultSharing sharing) =>
      TrainerResults.of(
        plans,
        history,
        sharing,
      ).where((results) => results.includesPlan(planId)).firstOrNull;
}

/// Udostępnia [ResultsOutbox] wszystkim ekranom, także podsumowaniu po
/// treningu, bez przekazywania go przez ekran treningu.
class OutboxScope extends InheritedWidget {
  const OutboxScope({super.key, required this.outbox, required super.child});

  final ResultsOutbox outbox;

  /// `null` poza aplikacją, np. w teście jednego ekranu.
  static ResultsOutbox? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OutboxScope>()?.outbox;

  @override
  bool updateShouldNotify(OutboxScope old) => outbox != old.outbox;
}
