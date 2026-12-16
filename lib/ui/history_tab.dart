import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/completed_workout.dart';
import '../domain/formatting.dart';
import 'formatting.dart';
import 'theme.dart';
import 'widgets/async_content.dart';
import 'widgets/completed_workout_details.dart';
import 'widgets/large_title_bar.dart';

/// Ukończone treningi, od najnowszego. Dotknięcie rozwija wyniki.
class HistoryTab extends StatelessWidget {
  const HistoryTab({super.key, required this.history});

  final HistoryRepository history;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const LargeTitleBar(title: 'Historia', canGoBack: false),
      body: AsyncContent<List<CompletedWorkout>>(
        load: history.loadAll,
        builder: (context, workouts) => workouts.isEmpty
            ? const _NoHistory()
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(
                  screenPadding,
                  8,
                  screenPadding,
                  24,
                ),
                itemCount: workouts.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, index) => _HistoryCard(workouts[index]),
              ),
      ),
    );
  }
}

class _NoHistory extends StatelessWidget {
  const _NoHistory();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Icon(Icons.history_rounded, size: 52, color: muted),
            Text(
              'Tu pojawią się ukończone treningi.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard(this.workout);

  final CompletedWorkout workout;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        title: Text(
          workout.workoutName,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        subtitle: Text(
          '${formatDateTime(workout.startedAt)}\n'
          'Serie: ${workout.totalSets} · '
          'Czas: ${formatDuration(workout.duration)}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
        children: [CompletedWorkoutDetails(workout)],
      ),
    );
  }
}
