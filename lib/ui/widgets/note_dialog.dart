import 'package:material_ui/material_ui.dart';

import '../../data/history_repository.dart';
import '../../domain/completed_workout.dart';
import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../editor/clean_text_formatter.dart';

/// Pyta o komentarz do treningu i zapisuje go w historii. Pusty tekst usuwa
/// komentarz. Zwraca zmieniony trening albo `null`, gdy nic się nie zmieniło.
Future<CompletedWorkout?> editWorkoutComment(
  BuildContext context,
  CompletedWorkout workout,
  HistoryRepository history,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final text = await showDialog<String>(
    context: context,
    builder: (_) => _NoteDialog(
      title: tr('Komentarz', 'Comment'),
      label: workout.workoutName,
      hint: tr('np. Bark bolał w 3. serii', 'e.g. Shoulder hurt in set 3'),
      initial: workout.comment,
      maxLength: CompletedWorkout.maxCommentLength,
      minLines: 3,
    ),
  );
  if (text == null || text == workout.comment) return null;
  final changed = workout.withComment(text);
  try {
    await history.add(changed);
  } on AppException catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(error.message)));
    return null;
  }
  return changed;
}

/// Pyta o własny powód opuszczenia treningu; pusty tekst usuwa powód.
Future<String?> showSkipNoteDialog(
  BuildContext context, {
  String initial = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _NoteDialog(
    title: tr('Inny powód', 'Other reason'),
    label: tr('Powód', 'Reason'),
    hint: tr('np. Wyjazd służbowy', 'e.g. Business trip'),
    initial: initial,
    maxLength: 100,
    minLines: 1,
  ),
);

/// Pyta o nazwę, pod którą ma się zapisać schemat treningu.
Future<String?> showSchemeNameDialog(
  BuildContext context, {
  String initial = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _NoteDialog(
    title: tr('Zapisz schemat', 'Save the scheme'),
    label: tr('Nazwa', 'Name'),
    hint: tr('np. Schody 4 × 4', 'e.g. Stairs 4 × 4'),
    initial: initial,
    maxLength: 40,
    minLines: 1,
  ),
);

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({
    required this.title,
    required this.label,
    required this.hint,
    required this.initial,
    required this.maxLength,
    required this.minLines,
  });

  final String title;
  final String label;
  final String hint;
  final String initial;
  final int maxLength;
  final int minLines;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() => Navigator.of(context).pop(_text.text.trim());

  @override
  Widget build(BuildContext context) {
    final isShort = widget.minLines == 1;
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: _text,
          autofocus: true,
          minLines: widget.minLines,
          maxLines: isShort ? 1 : 6,
          maxLength: widget.maxLength,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [CleanTextFormatter(singleLine: isShort)],
          decoration: InputDecoration(
            fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            labelText: widget.label,
            hintText: widget.hint,
            alignLabelWithHint: true,
          ),
          onSubmitted: isShort ? (_) => _save() : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('Anuluj', 'Cancel')),
        ),
        FilledButton(onPressed: _save, child: Text(tr('Zapisz', 'Save'))),
      ],
    );
  }
}
