import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import '../domain/workout.dart';
import 'widgets/async_content.dart';
import 'workout_preview_screen.dart';

/// Wersja wpisywana przez pipeline wydania (--dart-define=APP_VERSION).
const _appVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: 'deweloperska',
);

/// Lista planów i należących do nich treningów.
class WorkoutsTab extends StatelessWidget {
  const WorkoutsTab({super.key, required this.plans, required this.history});

  final PlanRepository plans;
  final HistoryRepository history;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AsyncContent<List<TrainingPlan>>(
      load: plans.loadAll,
      builder: (context, plans) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          for (final plan in plans) ...[
            Text(plan.name, style: theme.textTheme.titleLarge),
            if (plan.description.isNotEmpty)
              Text(
                plan.description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 12),
            for (final workout in plan.workouts)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _WorkoutCard(workout: workout, history: history),
              ),
            const SizedBox(height: 20),
          ],
          Text(
            'Wersja $_appVersion',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.workout, required this.history});

  final Workout workout;
  final HistoryRepository history;

  @override
  Widget build(BuildContext context) {
    final exercises = workout.exercisesIn(WorkoutPhase.main).length;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        title: Text(workout.name),
        subtitle: Text(
          [
            if (workout.description.isNotEmpty) workout.description,
            'Ćwiczenia: $exercises',
            'Serie: ${workout.workingSets}',
          ].join(' · '),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                WorkoutPreviewScreen(workout: workout, history: history),
          ),
        ),
      ),
    );
  }
}
