import 'package:material_ui/material_ui.dart';

/// Co zrobić z rozpoczętym treningiem.
enum LeaveChoice { save, discard }

/// Pyta o wyjście z treningu, w którym są zapisane serie. Zamknięcie panelu
/// oznacza powrót do treningu.
Future<LeaveChoice?> showLeaveWorkoutSheet(
  BuildContext context, {
  required int done,
  required int planned,
}) => showModalBottomSheet<LeaveChoice>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) {
    final theme = Theme.of(context);
    void choose(LeaveChoice? choice) => Navigator.of(context).pop(choice);
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(
            'Zakończyć trening?',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          Text(
            'Zapisane serie: $done z $planned.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          FilledButton(
            onPressed: () => choose(LeaveChoice.save),
            child: const Text('Zakończ i zapisz'),
          ),
          FilledButton.tonal(
            onPressed: () => choose(LeaveChoice.discard),
            style: FilledButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
            child: const Text('Porzuć bez zapisu'),
          ),
          FilledButton.tonal(
            onPressed: () => choose(null),
            child: const Text('Wróć do treningu'),
          ),
        ],
      ),
    );
  },
);
