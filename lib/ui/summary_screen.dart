import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/completed_workout.dart';
import '../domain/formatting.dart';
import 'theme.dart';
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
    return Scaffold(
      body: SafeArea(
        child: AsyncContent<void>(
          // Trening w toku znika dopiero po udanym zapisie do historii.
          load: () async {
            await history.add(workout);
            await history.discardUnfinished();
          },
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _results(context)),
              Padding(
                padding: const EdgeInsets.all(screenPadding),
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 58),
                  ),
                  child: const Text('Wróć do treningów'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(screenPadding, 32, screenPadding, 8),
      children: [
        Icon(Icons.check_circle_rounded, size: 72, color: colors.primary),
        const SizedBox(height: 16),
        Text(
          'Trening ukończony',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 4),
        Text(
          '${workout.workoutName} · zapisano w historii',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        Row(
          spacing: 10,
          children: [
            Expanded(child: _Figure('${workout.totalSets}', 'Serie')),
            Expanded(child: _Figure(formatDuration(workout.duration), 'Czas')),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: CompletedWorkoutDetails(workout),
          ),
        ),
      ],
    );
  }
}

/// Jedna duża liczba z podpisem.
class _Figure extends StatelessWidget {
  const _Figure(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          spacing: 4,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: theme.textTheme.displaySmall),
            ),
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
