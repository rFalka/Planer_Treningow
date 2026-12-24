import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/language.dart';
import 'clean_text_formatter.dart';

/// Pyta o tekst skopiowany z planu i od razu go czyta. Gdy [read] zgłosi błąd,
/// okno zostaje, żeby dało się poprawić tekst.
Future<T?> showPasteDialog<T extends Object>(
  BuildContext context, {
  required String title,
  required String explanation,
  required String hint,
  required T Function(String text) read,
}) => showDialog<T>(
  context: context,
  builder: (_) => _PasteDialog(
    title: title,
    explanation: explanation,
    hint: hint,
    read: read,
  ),
);

class _PasteDialog<T extends Object> extends StatefulWidget {
  const _PasteDialog({
    required this.title,
    required this.explanation,
    required this.hint,
    required this.read,
  });

  final String title;
  final String explanation;
  final String hint;
  final T Function(String text) read;

  @override
  State<_PasteDialog<T>> createState() => _PasteDialogState<T>();
}

class _PasteDialogState<T extends Object> extends State<_PasteDialog<T>> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _read() {
    try {
      Navigator.of(context).pop(widget.read(_text.text));
    } on ValidationException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(widget.explanation),
        TextField(
          controller: _text,
          autofocus: true,
          minLines: 4,
          maxLines: 10,
          keyboardType: TextInputType.multiline,
          inputFormatters: const [CleanTextFormatter()],
          decoration: InputDecoration(
            fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            hintText: widget.hint,
            hintMaxLines: 4,
            errorText: _error,
            errorMaxLines: 4,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(tr('Anuluj', 'Cancel')),
      ),
      FilledButton(onPressed: _read, child: Text(tr('Wczytaj', 'Read'))),
    ],
  );
}
