import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/skipped_workout.dart';
import 'note_dialog.dart';

/// Powód opuszczenia treningu jednym dotknięciem. Ponowne dotknięcie usuwa
/// wybór, bo powodu nie trzeba podawać. „Inny” pyta o własny powód.
class SkipReasonPicker extends StatelessWidget {
  const SkipReasonPicker({
    super.key,
    required this.reason,
    required this.onChanged,
  });

  final SkipReason? reason;
  final ValueChanged<SkipReason?> onChanged;

  Future<void> _choose(BuildContext context, SkipCause cause) async {
    final current = reason;
    if (cause != SkipCause.other) {
      onChanged(current?.cause == cause ? null : SkipReason(cause));
      return;
    }
    final note = await showSkipNoteDialog(
      context,
      initial: current?.note ?? '',
    );
    if (note == null) return;
    onChanged(note.isEmpty ? null : SkipReason(cause, note));
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final cause in SkipCause.values)
        _Pill(
          label: switch (reason) {
            final reason?
                when cause == SkipCause.other && reason.cause == cause =>
              reason.label,
            _ when cause == SkipCause.other => tr('Inny…', 'Other…'),
            _ => cause.label,
          },
          isSelected: reason?.cause == cause,
          onTap: () => _choose(context, cause),
        ),
    ],
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? colors.secondary : colors.surfaceContainerHighest,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: isSelected ? colors.onSecondary : colors.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
