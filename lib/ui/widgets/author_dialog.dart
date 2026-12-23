import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../editor/clean_text_formatter.dart';

/// Pyta o podpis w udostępnianych planach i w wynikach dla trenera. Zwraca
/// podpis, pusty tekst oznacza brak podpisu, a `null` rezygnację.
///
/// Z [isRequired] nie da się zapisać pustego: trener musi wiedzieć, czyje
/// wyniki dostał.
Future<String?> showAuthorDialog(
  BuildContext context, {
  String initial = '',
  bool isRequired = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _AuthorDialog(initial: initial, isRequired: isRequired),
);

class _AuthorDialog extends StatefulWidget {
  const _AuthorDialog({required this.initial, required this.isRequired});

  final String initial;
  final bool isRequired;

  @override
  State<_AuthorDialog> createState() => _AuthorDialogState();
}

class _AuthorDialogState extends State<_AuthorDialog> {
  late final _name = TextEditingController(text: widget.initial)
    ..addListener(() => setState(() {}));

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _canSave => !widget.isRequired || _name.text.trim().isNotEmpty;

  void _save() {
    if (_canSave) Navigator.of(context).pop(_name.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('Podpis', 'Signature')),
    scrollable: true,
    content: TextField(
      controller: _name,
      autofocus: true,
      textCapitalization: TextCapitalization.words,
      inputFormatters: const [CleanTextFormatter(singleLine: true)],
      decoration: InputDecoration(
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        labelText: tr('Imię i nazwisko', 'Full name'),
        hintText: tr('np. Jan Kubasiak', 'e.g. Jan Kubasiak'),
        helperText: widget.isRequired
            ? tr(
                'Trener zobaczy, od kogo są wyniki.',
                'Your coach will see who the results are from.',
              )
            : tr(
                'Widać go w planach, które udostępniasz, i w wynikach dla '
                    'trenera.',
                'It is shown on the plans you share and on the results for '
                    'your coach.',
              ),
        helperMaxLines: 3,
      ),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(tr('Anuluj', 'Cancel')),
      ),
      FilledButton(
        onPressed: _canSave ? _save : null,
        child: Text(tr('Zapisz', 'Save')),
      ),
    ],
  );
}
