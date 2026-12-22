import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/set_result.dart';
import 'number_field.dart';
import 'reserve_chips.dart';

/// Formularz wyniku jednej serii.
///
/// Pola wynikają z ćwiczenia: powtórzenia, czas albo długości, do tego ciężar
/// i RIR/SIR, jeśli plan ich używa. Przycisk zapisu stoi poza formularzem,
/// zawsze na dole ekranu, i wywołuje [SetFormState.save].
class SetForm extends StatefulWidget {
  const SetForm({
    super.key,
    required this.exercise,
    required this.setIndex,
    required this.onSave,
    this.side,
    this.suggestedValue,
    this.suggestedWeight,
  });

  final Exercise exercise;
  final int setIndex;

  /// Strona, której dotyczy wynik; `null` w ćwiczeniu na obie strony.
  final Side? side;

  /// Wynik wpisany na start, np. z pierwszej strony; `null` oznacza cel
  /// z planu.
  final int? suggestedValue;

  /// Ciężar wpisany na start: z poprzedniej serii albo docelowy.
  final double? suggestedWeight;

  /// Zapisuje wynik. Może zgłosić [AppException], który formularz pokaże.
  final void Function(SetResult result) onSave;

  @override
  State<SetForm> createState() => SetFormState();
}

class SetFormState extends State<SetForm> {
  late final _value = TextEditingController(
    text: '${widget.suggestedValue ?? widget.exercise.suggestedValue}',
  );
  late final _weight = TextEditingController(
    text: switch (widget.suggestedWeight) {
      final weight? => formatWeight(weight),
      null => '',
    },
  );
  final _reserve = TextEditingController();
  String? _error;

  /// Seria do upadku (AMRAP): z planu albo wybrana w trakcie.
  late bool _toFailure = widget.exercise.isAmrapSet(widget.setIndex);

  int? get _targetReserve => widget.exercise.reserveForSet(widget.setIndex);

  @override
  void dispose() {
    _value.dispose();
    _weight.dispose();
    _reserve.dispose();
    super.dispose();
  }

  /// Wpisuje propozycję asystenta; `null` zostawia pole bez zmian.
  void fill({double? weightKg, int? reps}) => setState(() {
    if (weightKg != null) _weight.text = formatWeight(weightKg);
    if (reps != null) _value.text = '$reps';
  });

  void save() {
    final measure = widget.exercise.measure;
    try {
      widget.onSave(
        SetResult(
          measure: measure,
          value: _read(_value, measure.label).toInt(),
          weightKg: _readOptional(_weight, tr('Ciężar', 'Weight')),
          reserve: _toFailure
              ? null
              : _readOptional(_reserve, measure.reserveLabel)?.toInt(),
          side: widget.side,
          toFailure: _toFailure,
        ),
      );
      setState(() => _error = null);
    } on AppException catch (error) {
      setState(() => _error = error.message);
    }
  }

  double _read(TextEditingController controller, String label) =>
      parseNumber(controller.text) ??
      (throw ValidationException(
        tr('$label: wpisz liczbę.', '$label: enter a number.'),
      ));

  double? _readOptional(TextEditingController controller, String label) =>
      controller.text.trim().isEmpty ? null : _read(controller, label);

  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercise;
    final target = _targetReserve;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        NumberField.large(
          label: exercise.measure.label,
          controller: _value,
          step: exercise.measure == Measure.seconds ? 5 : 1,
          startValue: exercise.suggestedValue.toDouble(),
        ),
        if (exercise.tracksWeight)
          NumberField.large(
            // W ćwiczeniu z masą ciała wpisuje się tylko obciążenie.
            label: exercise.usesBodyweight
                ? tr('Obciążenie (kg)', 'Added weight (kg)')
                : tr('Ciężar (kg)', 'Weight (kg)'),
            controller: _weight,
            step: exercise.weightStepKg,
            startValue: exercise.usesBodyweight ? exercise.weightStepKg : 20,
            decimal: true,
          ),
        if (target != null) _reserveField(exercise.measure, target),
        if (_error case final error?)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }

  /// RIR to kilka powtórzeń, więc wystarczą przyciski. SIR liczy się
  /// w sekundach i może być dowolny.
  Widget _reserveField(Measure measure, int target) =>
      measure == Measure.reps && target <= 5
      ? Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              if (!_toFailure)
                ReserveChips(
                  label: measure.reserveLabel,
                  target: target,
                  value: int.tryParse(_reserve.text),
                  onChanged: (value) =>
                      setState(() => _reserve.text = value?.toString() ?? ''),
                ),
              FilterChip(
                label: Text(tr('Do upadku (AMRAP)', 'To failure (AMRAP)')),
                selected: _toFailure,
                onSelected: (value) => setState(() => _toFailure = value),
              ),
            ],
          ),
        )
      : NumberField.large(
          label: tr(
            '${measure.reserveLabel} (cel $target)',
            '${measure.reserveLabel} (target $target)',
          ),
          controller: _reserve,
          startValue: target.toDouble(),
        );
}
