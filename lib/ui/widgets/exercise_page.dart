import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/formatting.dart';
import '../../domain/set_result.dart';
import '../../domain/workout.dart';
import 'countdown_dial.dart';
import 'exercise_notes_sheet.dart';
import 'set_form.dart';

/// Strona jednego ćwiczenia w trakcie treningu.
class ExercisePage extends StatelessWidget {
  const ExercisePage({
    super.key,
    required this.step,
    required this.results,
    required this.onSaveSet,
    required this.onUndoSet,
  });

  final WorkoutStep step;
  final List<SetResult> results;
  final void Function(SetResult result) onSaveSet;
  final VoidCallback onUndoSet;

  @override
  Widget build(BuildContext context) {
    final exercise = step.exercise;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _Header(exercise),
        const SizedBox(height: 16),
        _Targets(exercise),
        if (exercise.countdown case final duration?)
          Padding(
            padding: const EdgeInsets.only(top: 32),
            child: CountdownDial(duration: duration),
          ),
        if (step.recordsResults) ...[
          const SizedBox(height: 24),
          for (var index = 0; index < exercise.sets; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _setRow(context, index),
            ),
        ],
      ],
    );
  }

  /// Seria zapisana, bieżąca (z formularzem) albo dopiero planowana.
  Widget _setRow(BuildContext context, int index) {
    final theme = Theme.of(context);
    final exercise = step.exercise;
    final title = 'Seria ${index + 1}';

    if (index < results.length) {
      return Card(
        child: ListTile(
          leading: Icon(Icons.check_circle, color: theme.colorScheme.primary),
          title: Text(results[index].summary),
          subtitle: Text(title),
          trailing: index == results.length - 1
              ? IconButton(
                  onPressed: onUndoSet,
                  tooltip: 'Cofnij serię',
                  icon: const Icon(Icons.undo),
                )
              : null,
        ),
      );
    }
    if (index == results.length) {
      return Card(
        color: theme.colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              SetForm(
                // Nowa seria dostaje nowy, pusty formularz.
                key: ValueKey(index),
                exercise: exercise,
                setIndex: index,
                previous: results.lastOrNull,
                onSave: onSaveSet,
              ),
            ],
          ),
        ),
      );
    }
    final reserve = exercise.reserveForSet(index);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Text(
        [
          title,
          if (reserve != null) '${exercise.measure.reserveLabel} $reserve',
        ].join(' · '),
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.exercise);

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (exercise.group case final group?)
                Text(
                  group,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              Text(exercise.name, style: theme.textTheme.headlineMedium),
            ],
          ),
        ),
        if (hasExerciseNotes(exercise))
          IconButton(
            onPressed: () => showExerciseNotes(context, exercise),
            tooltip: 'Opis ćwiczenia',
            icon: const Icon(Icons.info_outline),
          ),
      ],
    );
  }
}

/// Parametry z planu: serie, cel, RIR/SIR, tempo i przerwa.
class _Targets extends StatelessWidget {
  const _Targets(this.exercise);

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reserve = exercise.reserveTargets;
    final values = {
      'Serie': '${exercise.sets}',
      'Cel': exercise.target,
      if (reserve.isNotEmpty) exercise.measure.reserveLabel: reserve.join('-'),
      'Tempo': ?exercise.pace,
      if (exercise.hasRest) 'Przerwa': formatDuration(exercise.rest),
    };
    return Wrap(
      spacing: 24,
      runSpacing: 12,
      children: [
        for (final MapEntry(key: label, :value) in values.entries)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(value, style: theme.textTheme.titleMedium),
            ],
          ),
      ],
    );
  }
}
