import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/exercise_blocks.dart';
import '../../domain/formatting.dart';
import '../../domain/set_result.dart';
import '../../domain/workout.dart';
import '../../domain/workout_session.dart';
import '../theme.dart';
import 'countdown_dial.dart';
import 'exercise_notes_sheet.dart';
import 'ramp_up_card.dart';
import 'set_form.dart';

/// Strona jednego ćwiczenia w trakcie treningu.
class ExercisePage extends StatelessWidget {
  const ExercisePage({
    super.key,
    required this.session,
    required this.stepIndex,
    required this.onChanged,
  });

  final WorkoutSession session;
  final int stepIndex;

  /// Wywoływane po każdej zmianie w [session], żeby ekran się odświeżył.
  final VoidCallback onChanged;

  WorkoutStep get step => session.workout.steps[stepIndex];

  List<SetResult> get results => session.resultsFor(stepIndex);

  void _saveSet(SetResult result) {
    session.logSet(stepIndex, result);
    onChanged();
  }

  void _undoSet() {
    session.undoLastSet(stepIndex);
    onChanged();
  }

  void _setTargetWeight(double? kilograms) {
    session.setTargetWeight(stepIndex, kilograms);
    onChanged();
  }

  void _toggleRampSet(int setIndex) {
    session.toggleRampSet(stepIndex, setIndex);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final exercise = step.exercise;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(step, session.workout.blockAt(stepIndex), stepIndex),
        Expanded(child: _content(context, exercise)),
      ],
    );
  }

  Widget _content(BuildContext context, Exercise exercise) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _Targets(exercise),
        if (exercise.countdown case final duration?)
          Padding(
            padding: const EdgeInsets.only(top: 32),
            child: CountdownDial(duration: duration),
          ),
        if (step.recordsResults) ...[
          const SizedBox(height: 24),
          // Po pierwszej serii roboczej karta tylko zajmowałaby miejsce.
          if (exercise.rampUp case final rampUp? when results.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: RampUpCard(
                rampUp: rampUp,
                perSide: exercise.perSide,
                targetWeight: session.targetWeightFor(stepIndex),
                isDone: (index) => session.isRampSetDone(stepIndex, index),
                onTargetChanged: _setTargetWeight,
                onToggle: _toggleRampSet,
              ),
            ),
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
          leading: Icon(Icons.check_circle, color: theme.colorScheme.secondary),
          title: Text(results[index].summary),
          subtitle: Text(title),
          trailing: index == results.length - 1
              ? IconButton(
                  onPressed: _undoSet,
                  tooltip: 'Cofnij serię',
                  icon: const Icon(Icons.undo),
                )
              : null,
        ),
      );
    }
    if (index == results.length) {
      final suggestedWeight =
          results.lastOrNull?.weightKg ?? session.targetWeightFor(stepIndex);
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
                // Nowa seria dostaje nowy formularz, a pierwsza odświeża się
                // także po zmianie ciężaru docelowego.
                key: ValueKey((index, suggestedWeight)),
                exercise: exercise,
                setIndex: index,
                suggestedWeight: suggestedWeight,
                onSave: _saveSet,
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

/// Nazwa ćwiczenia na tle w kolorze części treningu, tak jak w planie.
class _Header extends StatelessWidget {
  const _Header(this.step, this.block, this.stepIndex);

  final WorkoutStep step;
  final BlockRange block;
  final int stepIndex;

  /// Np. „Shoulder Superset · 1 z 2”.
  String _describeBlock(String name) {
    final size = block.end - block.start;
    return size == 1 ? name : '$name · ${stepIndex - block.start + 1} z $size';
  }

  @override
  Widget build(BuildContext context) {
    final exercise = step.exercise;
    final styles = Theme.of(context).textTheme;
    return Material(
      color: phaseColor(step.phase),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (exercise.group case final group?)
                    Text(
                      _describeBlock(group),
                      style: styles.labelLarge?.copyWith(color: Colors.black),
                    ),
                  Text(
                    exercise.name,
                    style: styles.headlineMedium?.copyWith(color: Colors.black),
                  ),
                ],
              ),
            ),
            if (hasExerciseNotes(exercise))
              IconButton(
                onPressed: () => showExerciseNotes(context, exercise),
                tooltip: 'Opis ćwiczenia',
                color: Colors.black,
                icon: const Icon(Icons.info_outline),
              ),
          ],
        ),
      ),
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
      if (exercise.hasSideRest)
        'Między stronami': formatDuration(exercise.sideRest),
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
