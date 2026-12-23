import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/plan_block.dart';
import '../../domain/week_change.dart';
import '../widgets/number_field.dart';
import '../widgets/value_stepper.dart';
import 'clean_text_formatter.dart';

/// Pole okna zmiany: podpis, podpowiedź zapisu i wartość na start.
typedef WeekChangeField = ({String label, String hint, String value});

/// Pyta o zmianę ćwiczenia od wybranego tygodnia; `null` oznacza rezygnację.
///
/// Numery tygodni liczą się w całym planie, jak na liście bloków. Puste pole
/// zostawia dotychczasową wartość.
Future<WeekChange?> showWeekChangeDialog(
  BuildContext context, {
  required BlockWeeks weeks,
  required int fromWeek,
  required WeekChangeField sets,
  required WeekChangeField amount,
  required WeekChangeField reserve,
  required WeekChange Function(
    int fromWeek,
    ({String sets, String amount, String reserve}) texts,
  )
  build,
}) => showDialog<WeekChange>(
  context: context,
  builder: (_) => _WeekChangeDialog(
    weeks: weeks,
    fromWeek: fromWeek,
    fields: [sets, amount, reserve],
    build: (week, texts) =>
        build(week, (sets: texts[0], amount: texts[1], reserve: texts[2])),
  ),
);

class _WeekChangeDialog extends StatefulWidget {
  const _WeekChangeDialog({
    required this.weeks,
    required this.fromWeek,
    required this.fields,
    required this.build,
  });

  final BlockWeeks weeks;

  /// Tydzień bloku, od którego zmiana ma obowiązywać na początek.
  final int fromWeek;
  final List<WeekChangeField> fields;

  /// Czyta pola i zgłasza błąd, gdy zmiana jest niemożliwa.
  final WeekChange Function(int fromWeek, List<String> texts) build;

  @override
  State<_WeekChangeDialog> createState() => _WeekChangeDialogState();
}

class _WeekChangeDialogState extends State<_WeekChangeDialog> {
  late final _controllers = [
    for (final field in widget.fields) TextEditingController(text: field.value),
  ];
  late int _fromWeek = widget.fromWeek.clamp(2, widget.weeks.count);
  String? _error;

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    try {
      final texts = [for (final controller in _controllers) controller.text];
      Navigator.of(context).pop(widget.build(_fromWeek, texts));
    } on ValidationException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fill = theme.colorScheme.surfaceContainerHighest;
    final week = widget.weeks.first + _fromWeek - 1;
    return AlertDialog(
      title: Text(tr('Zmiana w bloku', 'Change within the block')),
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('Od tygodnia', 'From week'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              ValueStepper(
                value: '$week',
                semanticsLabel: tr('Od tygodnia $week', 'From week $week'),
                lessTooltip: tr('Tydzień wcześniej', 'One week earlier'),
                moreTooltip: tr('Tydzień później', 'One week later'),
                background: fill,
                onLess: _fromWeek > 2
                    ? () => setState(() => _fromWeek--)
                    : null,
                onMore: _fromWeek < widget.weeks.count
                    ? () => setState(() => _fromWeek++)
                    : null,
              ),
            ],
          ),
          for (final (index, field) in widget.fields.indexed)
            TextField(
              controller: _controllers[index],
              onTap: () => selectAll(_controllers[index]),
              inputFormatters: const [CleanTextFormatter(singleLine: true)],
              decoration: InputDecoration(
                fillColor: fill,
                labelText: field.label,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                hintText: field.hint,
              ),
              onSubmitted: (_) => _save(),
            ),
          Text(
            tr(
              'Puste pole zostawia to, co było wcześniej.',
              'An empty field keeps what was there before.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (_error case final error?)
            Text(error, style: TextStyle(color: theme.colorScheme.error)),
        ],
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
