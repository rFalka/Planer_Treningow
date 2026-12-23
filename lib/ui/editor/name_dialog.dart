import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/weekday.dart';
import 'clean_text_formatter.dart';
import 'day_picker.dart';

typedef NameDialogResult = ({String name, String description, Weekday? day});

/// Pyta o nazwę i opis planu lub treningu, a z [asksForDay] także o dzień
/// tygodnia; `null` oznacza rezygnację.
Future<NameDialogResult?> showNameDialog(
  BuildContext context, {
  required String title,
  required String nameHint,
  String? descriptionHint,
  String name = '',
  String description = '',
  bool asksForDay = false,
  Weekday? day,
}) => showDialog<NameDialogResult>(
  context: context,
  builder: (_) => _NameDialog(
    title: title,
    nameHint: nameHint,
    descriptionHint: descriptionHint,
    name: name,
    description: description,
    asksForDay: asksForDay,
    day: day,
  ),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.nameHint,
    this.descriptionHint,
    required this.name,
    required this.description,
    required this.asksForDay,
    required this.day,
  });

  final String title;
  final String nameHint;

  /// Podpowiedź opisu; `null` ukrywa to pole.
  final String? descriptionHint;
  final String name;
  final String description;
  final bool asksForDay;
  final Weekday? day;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _description = TextEditingController(text: widget.description);
  late Weekday? _day = widget.day;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = tr('Wpisz nazwę.', 'Enter a name.'));
      return;
    }
    Navigator.of(context)
        .pop((name: name, description: _description.text.trim(), day: _day));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    // Siedem dni w rzędzie potrzebuje szerszego okna.
    insetPadding: EdgeInsets.symmetric(
      horizontal: widget.asksForDay ? 20 : 40,
      vertical: 24,
    ),
    content: _fields(context),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(tr('Anuluj', 'Cancel')),
      ),
      FilledButton(onPressed: _save, child: Text(tr('Zapisz', 'Save'))),
    ],
  );

  Widget _fields(BuildContext context) {
    // Karta okna ma ten sam kolor co zwykłe pole, więc tu pole jest jaśniejsze.
    final fill = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: const [CleanTextFormatter(singleLine: true)],
          decoration: InputDecoration(
            fillColor: fill,
            labelText: tr('Nazwa', 'Name'),
            hintText: widget.nameHint,
            errorText: _error,
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _save(),
        ),
        if (widget.descriptionHint case final hint?)
          TextField(
            controller: _description,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: const [CleanTextFormatter(singleLine: true)],
            decoration: InputDecoration(
              fillColor: fill,
              labelText: tr('Opis (opcjonalnie)', 'Description (optional)'),
              hintText: hint,
            ),
            onSubmitted: (_) => _save(),
          ),
        if (widget.asksForDay)
          DayPicker(
            value: _day,
            onChanged: (day) => setState(() => _day = day),
          ),
      ],
    );
  }
}
