import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/completed_workout.dart';
import '../domain/formatting.dart';
import 'formatting.dart';
import 'widgets/async_content.dart';
import 'widgets/completed_workout_details.dart';

/// Ukończone treningi, od najnowszego. Dotknięcie rozwija wyniki.
class HistoryTab extends StatelessWidget {
  const HistoryTab({super.key, required this.history});

  final HistoryRepository history;

  @override
  Widget build(BuildContext context) {
    return AsyncContent<List<CompletedWorkout>>(
      load: history.loadAll,
      builder: (context, workouts) {
        if (workouts.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Tu pojawią się ukończone treningi.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          itemCount: workouts.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, index) => _HistoryCard(workouts[index]),
        );
      },
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard(this.workout);

  final CompletedWorkout workout;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        title: Text(workout.workoutName),
        subtitle: Text(
          '${formatDateTime(workout.startedAt)}\n'
          'Serie: ${workout.totalSets} · '
          'Czas: ${formatDuration(workout.duration)}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [CompletedWorkoutDetails(workout)],
      ),
    );
  }
}
