import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/intensity_targets.dart';
import '../../domain/language.dart';
import 'number_field.dart';

/// Pyta o moc progową. Zwraca nową wartość, `null` w środku po usunięciu,
/// a samo `null`, gdy nic się nie zmieniło.
Future<({int? power})?> showThresholdPowerDialog(
  BuildContext context, {
  required int? initial,
}) => showDialog<({int? power})>(
  context: context,
  builder: (_) => _ThresholdPowerDialog(initial),
);

class _ThresholdPowerDialog extends StatefulWidget {
  const _ThresholdPowerDialog(this.initial);

  final int? initial;

  @override
  State<_ThresholdPowerDialog> createState() => _ThresholdPowerDialogState();
}

class _ThresholdPowerDialogState extends State<_ThresholdPowerDialog> {
  late final _power = TextEditingController(text: '${widget.initial ?? ''}');
  String? _error;

  @override
  void dispose() {
    _power.dispose();
    super.dispose();
  }

  void _save() {
    final text = _power.text.trim();
    try {
      final power = text.isEmpty
          ? null
          : IntensityTargets.checkPower(int.tryParse(text) ?? 0);
      Navigator.of(context).pop((power: power));
    } on ValidationException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('Moc progowa (FTP)', 'Threshold power (FTP)')),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Text(
          tr(
            'Moc, którą utrzymasz przez około godzinę. Plan z „% FTP” pokaże '
                'wtedy waty.',
            'The power you can hold for about an hour. A plan with “% FTP” '
                'will then show watts.',
          ),
        ),
        NumberInput(
          label: tr('Moc progowa w watach', 'Threshold power in watts'),
          controller: _power,
          hint: tr('np. 220', 'e.g. 220'),
        ),
        if (_error case final error?)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
    actions: [
      if (widget.initial != null)
        TextButton(
          onPressed: () => Navigator.of(context).pop((power: null)),
          child: Text(tr('Usuń', 'Remove')),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(tr('Anuluj', 'Cancel')),
      ),
      FilledButton(onPressed: _save, child: Text(tr('Zapisz', 'Save'))),
    ],
  );
}
