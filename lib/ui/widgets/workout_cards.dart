import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/history_repository.dart';
import '../../domain/strength_test.dart';
import '../../domain/workout.dart';
import '../session_screen.dart';
import '../settings_controller.dart';
import '../theme.dart';
import '../workout_preview_screen.dart';

/// Treningi planu jako duże karty. Dotknięcie karty otwiera podgląd, a okrągły
/// przycisk od razu zaczyna trening.
class WorkoutCards extends StatelessWidget {
  const WorkoutCards({super.key, required this.plan, required this.history});

  final TrainingPlan plan;
  final HistoryRepository history;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      for (final workout in plan.workouts)
        _WorkoutCard(
          workout: workout,
          history: history,
          assistantEnabled: plan.assistantEnabled,
          fromTrainer: plan.isFromTrainer,
          taper: plan.taperPhaseAt(clock.now()),
        ),
    ],
  );
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({
    required this.workout,
    required this.history,
    required this.assistantEnabled,
    required this.fromTrainer,
    this.taper,
  });

  final Workout workout;
  final HistoryRepository history;
  final bool assistantEnabled;
  final bool fromTrainer;
  final TaperPhase? taper;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => WorkoutPreviewScreen(
              workout: workout,
              history: history,
              assistantEnabled: assistantEnabled,
              fromTrainer: fromTrainer,
              taper: taper,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(workout.name, style: theme.textTheme.headlineSmall),
              if (workout.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    workout.description,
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
                        ? () => Navigator.of(context).push(
                            SessionScreen.route(
                              workout,
                              history,
                              assistantEnabled: assistantEnabled,
                              fromTrainer: fromTrainer,
                              settings: SettingsScope.read(context),
                              taper: taper,
                            ),
                          )
                        : null,
                    tooltip: 'Rozpocznij: ${workout.name}',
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
