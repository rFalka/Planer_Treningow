import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/plan_block.dart';
import '../widgets/tile_description.dart';
import '../widgets/value_stepper.dart';
import 'clean_text_formatter.dart';

typedef BlockDialogResult = ({String name, int weeks, bool isDeload});

/// Pyta o nazwę bloku, liczbę tygodni i to, czy jest deloadem; `null`
/// oznacza rezygnację. [note] to dodatkowe zdanie pod polami.
Future<BlockDialogResult?> showBlockDialog(
  BuildContext context, {
  required String title,
  required PlanBlock block,
  required String action,
  String? note,
}) => showDialog<BlockDialogResult>(
  context: context,
  builder: (_) =>
      _BlockDialog(title: title, block: block, action: action, note: note),
);

class _BlockDialog extends StatefulWidget {
  const _BlockDialog({
    required this.title,
    required this.block,
    required this.action,
    required this.note,
  });

  final String title;
  final PlanBlock block;
  final String action;
  final String? note;

  @override
  State<_BlockDialog> createState() => _BlockDialogState();
}

class _BlockDialogState extends State<_BlockDialog> {
  late final _name = TextEditingController(text: widget.block.name);
  late int _weeks = widget.block.weeks ?? 4;
  late bool _isDeload = widget.block.isDeload;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() =>
      Navigator.of(context)
          .pop((name: _name.text.trim(), weeks: _weeks, isDeload: _isDeload));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: const [CleanTextFormatter(singleLine: true)],
            decoration: InputDecoration(
              fillColor: theme.colorScheme.surfaceContainerHighest,
              labelText: tr(
                'Nazwa bloku (opcjonalnie)',
                'Block name (optional)',
              ),
              hintText: tr('np. Akumulacja', 'e.g. Accumulation'),
            ),
            onSubmitted: (_) => _save(),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('Tygodnie', 'Weeks'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              ValueStepper(
                value: '$_weeks',
                semanticsLabel: tr('Tygodnie: $_weeks', 'Weeks: $_weeks'),
                lessTooltip: tr('Tydzień mniej', 'One week less'),
                moreTooltip: tr('Tydzień więcej', 'One week more'),
                background: theme.colorScheme.surfaceContainerHighest,
                onLess: _weeks > 1 ? () => setState(() => _weeks--) : null,
                onMore: _weeks < PlanBlock.maxWeeks
                    ? () => setState(() => _weeks++)
                    : null,
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Deload', 'Deload')),
            subtitle: TileDescription(
              tr(
                'Progresja w tym czasie czeka, a sygnały zastoju i spadku go '
                    'pomijają.',
                'Progression waits during it, and plateau and decline signals '
                    'skip it.',
              ),
            ),
            value: _isDeload,
            onChanged: (value) => setState(() => _isDeload = value),
          ),
          if (widget.note case final note?)
            Text(
              note,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('Anuluj', 'Cancel')),
        ),
        FilledButton(onPressed: _save, child: Text(widget.action)),
      ],
    );
  }
}
