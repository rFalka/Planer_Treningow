import 'package:material_ui/material_ui.dart';

import '../../domain/completed_workout.dart';

/// Wyniki ukończonego treningu, ćwiczenie po ćwiczeniu.
class CompletedWorkoutDetails extends StatelessWidget {
  const CompletedWorkoutDetails(this.workout, {super.key});

  final CompletedWorkout workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final log in workout.logs)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(log.exerciseName, style: theme.textTheme.titleMedium),
              for (final (index, result) in log.results.indexed)
                Text(
                  'Seria ${index + 1}: ${result.summary}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
