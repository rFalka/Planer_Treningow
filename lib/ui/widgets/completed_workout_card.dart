import 'package:material_ui/material_ui.dart';

import '../../domain/completed_workout.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import 'completed_workout_details.dart';
import 'tile_description.dart';
import 'workout_comment.dart';

/// Ukończony trening; dotknięcie rozwija wyniki, a komentarz widać zawsze.
///
/// Ta sama karta jest w Postępach, w podsumowaniu tygodnia i u trenera.
class CompletedWorkoutCard extends StatelessWidget {
  const CompletedWorkoutCard(
    this.workout, {
    super.key,
    this.onExercise,
    this.onDelete,
    this.onComment,
  });

  final CompletedWorkout workout;

  /// Po dotknięciu nazwy ćwiczenia; `null`, gdy nie da się go otworzyć.
  final ValueChanged<ExerciseLog>? onExercise;

  /// Usuwa trening; bez niego nie ma przycisku.
  final VoidCallback? onDelete;

  /// Otwiera edycję komentarza; bez niej komentarz jest tylko do czytania.
  final VoidCallback? onComment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExpansionTile(
            shape: const Border(),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 6,
            ),
            title: Text(workout.workoutName, style: theme.textTheme.titleLarge),
            subtitle: TileDescription(
              [
                [
                  formatDateTime(workout.startedAt),
                  if (workout.origin?.week case final week?)
                    tr('tydzień $week', 'week $week'),
                ].join(' · '),
                [
                  if (workout.totalSets > 0)
                    tr(
                      'Serie: ${workout.totalSets}',
                      'Sets: ${workout.totalSets}',
                    ),
                  tr(
                    'Czas: ${formatDuration(workout.duration)}',
                    'Time: ${formatDuration(workout.duration)}',
                  ),
                ].join(' · '),
              ].join('\n'),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
            children: [
              CompletedWorkoutDetails(workout, onExercise: onExercise),
              if (onDelete case final delete?)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: delete,
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(tr('Usuń trening', 'Delete workout')),
                  ),
                ),
            ],
          ),
          if (workout.comment.isNotEmpty || onComment != null) ...[
            const Divider(),
            WorkoutComment(workout.comment, onEdit: onComment),
          ],
        ],
      ),
    );
  }
}
