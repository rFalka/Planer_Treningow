import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/exercise.dart';
import '../domain/workout.dart';
import '../domain/workout_session.dart';
import 'session_screen.dart';
import 'theme.dart';

/// Podgląd całego treningu przed rozpoczęciem.
class WorkoutPreviewScreen extends StatelessWidget {
  const WorkoutPreviewScreen({
    super.key,
    required this.workout,
    required this.history,
  });

  final Workout workout;
  final HistoryRepository history;

  void _start(BuildContext context) {
    final session = WorkoutSession(workout: workout, startedAt: clock.now());
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SessionScreen(session: session, history: history),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium
        ?.copyWith(color: Colors.black);
    return Scaffold(
      appBar: AppBar(title: Text(workout.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (final phase in WorkoutPhase.values)
            if (workout.exercisesIn(phase).isNotEmpty) ...[
              Container(
                color: phaseColor(phase),
                margin: const EdgeInsets.only(top: 12, bottom: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Text(phase.label, style: titleStyle),
              ),
              for (final exercise in workout.exercisesIn(phase))
                _ExerciseRow(exercise),
            ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: workout.canStart ? () => _start(context) : null,
          icon: const Icon(Icons.play_arrow),
          label: Text(
            workout.canStart
                ? 'Rozpocznij trening'
                : 'Najpierw dodaj ćwiczenia główne',
          ),
        ),
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow(this.exercise);

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(exercise.name),
                if (exercise.group case final group?) Text(group, style: muted),
              ],
            ),
          ),
          Expanded(
            child: Text(
              '${exercise.sets} × ${exercise.target}',
              textAlign: TextAlign.end,
              style: muted,
            ),
          ),
        ],
      ),
    );
  }
}
