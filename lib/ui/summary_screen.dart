import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/completed_workout.dart';
import '../domain/formatting.dart';
import 'widgets/async_content.dart';
import 'widgets/completed_workout_details.dart';

/// Podsumowanie po treningu. Zapisuje go do historii i pozwala ponowić zapis,
/// gdy się nie powiedzie, żeby wyniki nie przepadły.
class SummaryScreen extends StatelessWidget {
  const SummaryScreen({
    super.key,
    required this.workout,
    required this.history,
  });

  final CompletedWorkout workout;
  final HistoryRepository history;

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Podsumowanie'),
        automaticallyImplyLeading: false,
      ),
      body: AsyncContent<void>(
        load: () => history.add(workout),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(workout.workoutName, style: styles.headlineMedium),
            const SizedBox(height: 4),
            Text(
              'Zapisano w historii · Serie: ${workout.totalSets} · '
              'Czas: ${formatDuration(workout.duration)}',
            ),
            const SizedBox(height: 24),
            CompletedWorkoutDetails(workout),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Wróć do treningów'),
            ),
          ],
        ),
      ),
    );
  }
}
