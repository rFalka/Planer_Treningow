import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';

/// Wysuwany panel z uwagami trenera i objaśnieniem tempa.
Future<void> showExerciseNotes(BuildContext context, Exercise exercise) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _ExerciseNotes(exercise),
  );
}

/// Czy panel miałby co pokazać.
bool hasExerciseNotes(Exercise exercise) =>
    exercise.notes.isNotEmpty || exercise.paceDescription != null;

class _ExerciseNotes extends StatelessWidget {
  const _ExerciseNotes(this.exercise);

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        children: [
          Text(exercise.name, style: styles.titleLarge),
          const SizedBox(height: 16),
          for (final note in exercise.notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  const Text('•'),
                  Expanded(child: Text(note)),
                ],
              ),
            ),
          if (exercise.paceDescription case final description?) ...[
            const SizedBox(height: 8),
            Text('Tempo ${exercise.pace}', style: styles.titleSmall),
            const SizedBox(height: 4),
            Text(description),
          ],
        ],
      ),
    );
  }
}
