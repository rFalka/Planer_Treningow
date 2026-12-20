import 'package:material_ui/material_ui.dart';

import '../editor/clean_text_formatter.dart';

/// Pyta o podpis w udostępnianych planach. Zwraca podpis, pusty tekst
/// oznacza brak podpisu, a `null` rezygnację.
Future<String?> showAuthorDialog(BuildContext context, {String initial = ''}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _AuthorDialog(initial: initial),
    );

class _AuthorDialog extends StatefulWidget {
  const _AuthorDialog({required this.initial});

  final String initial;

  @override
  State<_AuthorDialog> createState() => _AuthorDialogState();
}

class _AuthorDialogState extends State<_AuthorDialog> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() => Navigator.of(context).pop(_name.text.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Podpis w planach'),
    scrollable: true,
    content: TextField(
      controller: _name,
      autofocus: true,
      textCapitalization: TextCapitalization.words,
      inputFormatters: const [CleanTextFormatter(singleLine: true)],
      decoration: InputDecoration(
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        labelText: 'Imię i nazwisko',
        hintText: 'np. Jan Kubasiak',
        helperText: 'Klient zobaczy podpis przy planie.',
        helperMaxLines: 2,
      ),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Anuluj'),
      ),
      FilledButton(onPressed: _save, child: const Text('Zapisz')),
    ],
  );
}
