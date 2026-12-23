import 'package:material_ui/material_ui.dart';

import '../../domain/completed_workout.dart';
import '../../domain/endurance_progress.dart';
import '../../domain/endurance_result.dart';
import '../../domain/heart_rate_analysis.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import 'heart_rate_summary.dart';

/// Wyniki ukończonego treningu, ćwiczenie po ćwiczeniu, a pod protokołem
/// tętno, jeśli dołączono plik z zegarka.
class CompletedWorkoutDetails extends StatelessWidget {
  const CompletedWorkoutDetails(
    this.workout, {
    super.key,
    this.onExercise,
    this.onHeartRate,
  });

  final CompletedWorkout workout;

  /// Wywoływane po dotknięciu nazwy ćwiczenia, np. żeby otworzyć jego
  /// historię; `null`, gdy nazwy nie da się dotknąć.
  final ValueChanged<ExerciseLog>? onExercise;

  /// Otwiera pełną analizę tętna; `null`, gdy wystarcza skrót.
  final ValueChanged<EnduranceEntry>? onHeartRate;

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
              switch (onExercise) {
                final open? => InkWell(
                  onTap: () => open(log),
                  borderRadius: BorderRadius.circular(8),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          log.exerciseName,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
                null => Text(
                  log.exerciseName,
                  style: theme.textTheme.titleMedium,
                ),
              },
              ExerciseLogLines(log),
              for (final entry in EnduranceEntry.from(workout, log))
                if (HeartRateAnalysis.of(entry) case final analysis?)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: HeartRateSummary(
                      analysis,
                      onOpen: switch (onHeartRate) {
                        final open? => () => open(entry),
                        null => null,
                      },
                    ),
                  ),
            ],
          ),
      ],
    );
  }
}

/// Serie jednego ćwiczenia, każda w osobnym wierszu, np. „Seria 1: 8 powt.”.
class ExerciseLogLines extends StatelessWidget {
  const ExerciseLogLines(this.log, {super.key});

  final ExerciseLog log;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        for (final (index, result) in log.results.indexed)
          Text(
            switch (result.side) {
              // Protokół ma jeden wynik, więc numer serii nic nie mówi.
              _ when result is EnduranceResult => keepItems(result.summary),
              final side? => tr(
                'Seria ${log.setNumber(index)}, ${side.label}: '
                    '${result.summary}',
                'Set ${log.setNumber(index)}, ${side.label}: '
                    '${result.summary}',
              ),
              null => tr(
                'Seria ${index + 1}: ${result.summary}',
                'Set ${index + 1}: ${result.summary}',
              ),
            },
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
