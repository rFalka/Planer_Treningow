import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/formatting.dart';
import '../../domain/set_result.dart';
import 'number_field.dart';

/// Formularz wyniku jednej serii.
///
/// Pola wynikają z ćwiczenia: powtórzenia, czas albo długości, do tego ciężar
/// i RIR/SIR, jeśli plan ich używa.
class SetForm extends StatefulWidget {
  const SetForm({
    super.key,
    required this.exercise,
    required this.setIndex,
    required this.onSave,
    this.previous,
  });

  final Exercise exercise;
  final int setIndex;

  /// Poprzednia seria; jej ciężar jest podpowiadany w tej.
  final SetResult? previous;

  /// Zapisuje wynik. Może zgłosić [AppException], który formularz pokaże.
  final void Function(SetResult result) onSave;

  @override
  State<SetForm> createState() => _SetFormState();
}

class _SetFormState extends State<SetForm> {
  late final _value = TextEditingController(
    text: '${widget.exercise.suggestedValue}',
  );
  late final _weight = TextEditingController(
    text: switch (widget.previous?.weightKg) {
      final weight? => formatWeight(weight),
      null => '',
    },
  );
  final _reserve = TextEditingController();
  String? _error;

  int? get _targetReserve => widget.exercise.reserveForSet(widget.setIndex);

  @override
  void dispose() {
    _value.dispose();
    _weight.dispose();
    _reserve.dispose();
    super.dispose();
  }

  void _save() {
    final measure = widget.exercise.measure;
    try {
      widget.onSave(
        SetResult(
          measure: measure,
          value: _read(_value, measure.label).toInt(),
          weightKg: _readOptional(_weight, 'Ciężar'),
          reserve: _readOptional(_reserve, measure.reserveLabel)?.toInt(),
        ),
      );
      setState(() => _error = null);
    } on AppException catch (error) {
      setState(() => _error = error.message);
    }
  }

  double _read(TextEditingController controller, String label) =>
      parseNumber(controller.text) ??
      (throw ValidationException('$label: wpisz liczbę.'));

  double? _readOptional(TextEditingController controller, String label) =>
      controller.text.trim().isEmpty ? null : _read(controller, label);

  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercise;
    final target = _targetReserve;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: NumberField(
                label: exercise.measure.label,
                controller: _value,
                step: exercise.measure == Measure.seconds ? 5 : 1,
                startValue: exercise.suggestedValue.toDouble(),
              ),
            ),
            if (exercise.tracksWeight)
              Expanded(
                child: NumberField(
                  label: 'Ciężar (kg)',
                  controller: _weight,
                  step: 2.5,
                  startValue: 20,
                  decimal: true,
                ),
              ),
          ],
        ),
        Row(
          spacing: 12,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (target != null)
              Expanded(
                child: NumberField(
                  label: exercise.measure.reserveLabel,
                  controller: _reserve,
                  startValue: target.toDouble(),
                  hint: 'cel $target',
                ),
              ),
            Expanded(
              child: FilledButton(
                onPressed: _save,
                child: const Text('Zapisz serię'),
              ),
            ),
          ],
        ),
        if (_error case final error?)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}
