import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';

/// Co zrobić z rozpoczętym treningiem.
enum WorkoutChoice {
  resume('Wróć do treningu', 'Back to the workout'),
  save('Zakończ i zapisz', 'Finish and save'),
  discard('Porzuć bez zapisu', 'Discard without saving');

  const WorkoutChoice(this._polish, this._english);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
}

/// Pyta, co zrobić z treningiem, w którym są zapisane serie. Pierwsza
/// z [choices] jest wyróżniona.
///
/// Zwraca `null`, gdy użytkownik zamknął panel bez wyboru. Z [isDismissible]
/// równym `false` nie da się tego zrobić, także przyciskiem „wstecz”.
Future<WorkoutChoice?> showWorkoutChoiceSheet(
  BuildContext context, {
  required String title,
  required String details,
  required List<WorkoutChoice> choices,
  bool isDismissible = true,
}) => showModalBottomSheet<WorkoutChoice>(
  context: context,
  showDragHandle: isDismissible,
  isDismissible: isDismissible,
  enableDrag: isDismissible,
  isScrollControlled: true,
  builder: (context) {
    final theme = Theme.of(context);
    Widget button(WorkoutChoice choice) {
      void choose() => Navigator.of(context).pop(choice);
      final label = Text(choice.label);
      if (choice == choices.first) {
        return FilledButton(onPressed: choose, child: label);
      }
      return FilledButton.tonal(
        onPressed: choose,
        style: choice == WorkoutChoice.discard
            ? FilledButton.styleFrom(foregroundColor: theme.colorScheme.error)
            : null,
        child: label,
      );
    }

    return PopScope(
      canPop: isDismissible,
      child: SafeArea(
        minimum: EdgeInsets.fromLTRB(16, isDismissible ? 0 : 24, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            Text(
              details,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            for (final choice in choices) button(choice),
          ],
        ),
      ),
    );
  },
);
