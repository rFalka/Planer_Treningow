import 'package:material_ui/material_ui.dart';

import '../../data/history_repository.dart';
import '../../domain/completed_workout.dart';
import '../../domain/language.dart';
import '../../domain/training_plan.dart';
import '../../domain/week_agenda.dart';
import '../../domain/workout.dart';
import '../formatting.dart';
import '../session_screen.dart';
import '../theme.dart';
import '../workout_preview_screen.dart';

/// Treningi planu na ten tydzień jako duże karty, dzisiejsze na górze.
/// Dotknięcie karty otwiera podgląd, a okrągły przycisk od razu zaczyna
/// trening.
class WorkoutCards extends StatelessWidget {
  const WorkoutCards({
    super.key,
    required this.plan,
    required this.history,
    required this.now,
    this.done = const [],
  });

  final TrainingPlan plan;
  final HistoryRepository history;
  final DateTime now;

  /// Ukończone treningi, z których te z tego tygodnia dostają znacznik.
  final List<CompletedWorkout> done;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      for (final item in weekAgenda(plan, done, now))
        _WorkoutCard(plan: plan, item: item, history: history),
    ],
  );
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({
    required this.plan,
    required this.item,
    required this.history,
  });

  final TrainingPlan plan;
  final AgendaItem item;
  final HistoryRepository history;

  Workout get workout => item.workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => WorkoutPreviewScreen(
              plan: plan,
              workout: workout,
              history: history,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.isToday || item.isDone)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _Mark(item),
                ),
              Text(workout.name, style: theme.textTheme.headlineSmall),
              if (workout.caption.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    workout.caption,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 24,
                      runSpacing: 8,
                      children: [
                        for (final phase in WorkoutPhase.values)
                          _count(theme, phase),
                      ],
                    ),
                  ),
                  IconButton.filled(
                    onPressed: workout.canStart
                        ? () => SessionScreen.start(
                            context,
                            plan,
                            workout,
                            history,
                          )
                        : null,
                    tooltip: tr(
                      'Rozpocznij: ${workout.name}',
                      'Start: ${workout.name}',
                    ),
                    iconSize: 34,
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(60),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _count(ThemeData theme, WorkoutPhase phase) {
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          '${workout.exercisesIn(phase).length}',
          style: theme.textTheme.displaySmall?.copyWith(
            color: phaseColor(colors, phase),
          ),
        ),
        Text(
          phase.label.toLowerCase(),
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Znacznik nad nazwą: trening na dziś albo zrobiony w tym tygodniu.
class _Mark extends StatelessWidget {
  const _Mark(this.item);

  final AgendaItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, text, color) = switch (item.doneAt) {
      final at? => (
        Icons.check_circle_rounded,
        tr('Zrobiony ${formatShortDate(at)}', 'Done ${formatShortDate(at)}'),
        theme.colorScheme.onSurfaceVariant,
      ),
      null => (
        Icons.today_rounded,
        tr('Dziś', 'Today'),
        theme.colorScheme.tertiary,
      ),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Icon(icon, size: 18, color: color),
        Text(text, style: theme.textTheme.labelLarge?.copyWith(color: color)),
      ],
    );
  }
}
