import 'package:material_ui/material_ui.dart';

import '../../domain/completed_workout.dart';
import '../../domain/endurance_progress.dart';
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
    this.onAttach,
    this.onHeartRate,
  });

  final CompletedWorkout workout;

  /// Po dotknięciu nazwy ćwiczenia; `null`, gdy nie da się go otworzyć.
  final ValueChanged<ExerciseLog>? onExercise;

  /// Usuwa trening; bez niego nie ma przycisku.
  final VoidCallback? onDelete;

  /// Otwiera edycję komentarza; bez niej komentarz jest tylko do czytania.
  final VoidCallback? onComment;

  /// Dołącza albo zmienia tętno z zegarka. Przycisk jest tylko przy treningu
  /// z protokołem, bo z niego pochodzą godziny interwałów.
  final VoidCallback? onAttach;

  /// Otwiera pełną analizę tętna; bez niej jest sam skrót.
  final ValueChanged<EnduranceEntry>? onHeartRate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasHeartRate = workout.heartRate != null;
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
                  if (hasHeartRate) tr('z tętnem', 'with heart rate'),
                ].join(' · '),
              ].join('\n'),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
            children: [
              CompletedWorkoutDetails(
                workout,
                onExercise: onExercise,
                onHeartRate: onHeartRate,
              ),
              if (onAttach case final attach? when workout.endurance.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: attach,
                    icon: const Icon(Icons.monitor_heart_outlined),
                    label: Text(
                      hasHeartRate
                          ? tr('Zmień tętno', 'Change the heart rate')
                          : tr('Dołącz tętno z zegarka', 'Attach heart rate'),
                    ),
                  ),
                ),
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
