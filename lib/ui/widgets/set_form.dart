import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/set_result.dart';
import 'number_field.dart';
import 'set_editor.dart';

/// Formularz wyniku jednej zwykłej serii.
///
/// Pola wynikają z ćwiczenia: powtórzenia, czas albo długości, do tego ciężar
/// i RIR/SIR, jeśli plan ich używa.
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

  /// Zapisuje wynik. Może zgłosić błąd, który formularz pokaże.
  final void Function(SetResult result) onSave;

  @override
  State<SetForm> createState() => _SetFormState();
}

class _SetFormState extends SetEditorState<SetForm> {
  final _value = TextEditingController();

  /// Seria do upadku (AMRAP): z planu albo wybrana w trakcie.
  late bool _toFailure = exercise.isAmrapSet(setIndex);

  @override
  Exercise get exercise => widget.exercise;

  @override
  int get setIndex => widget.setIndex;

  @override
  void Function(SetResult result) get onSave => widget.onSave;

  @override
  void initState() {
    super.initState();
    // Zero to brak celu, np. w AMRAP-ie na czas: pole czeka na wynik.
    final value = widget.suggestedValue ?? exercise.suggestedValueFor(setIndex);
    if (value > 0) _value.text = '$value';
    if (widget.suggestedWeight case final kg?) weight.text = formatWeight(kg);
  }

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  void fill({double? weightKg, int? reps}) {
    super.fill(weightKg: weightKg);
    if (reps != null) setState(() => _value.text = '$reps');
  }

  @override
  SetResult readResult() => SetResult(
    measure: exercise.measure,
    value: read(_value, exercise.measure.label).toInt(),
    weightKg: readWeight(),
    reserve: _toFailure ? null : readReserve(),
    side: widget.side,
    toFailure: _toFailure,
  );

  @override
  Widget build(BuildContext context) => column([
    NumberField.large(
      label: exercise.measure.label,
      controller: _value,
      step: exercise.measure == Measure.seconds ? 5 : 1,
      startValue: math.max(1, exercise.suggestedValueFor(setIndex)).toDouble(),
    ),
    if (exercise.tracksWeight) weightField(),
    if (exercise.asksReserve(setIndex))
      hasReserveChips
          ? Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  if (!_toFailure) reserveField(targetReserve),
                  // Serii w drodze do najcięższej nie robi się do upadku.
                  if (setIndex >= exercise.setsBeforeTop)
                    FilterChip(
                      label: Text(
                        tr('Do upadku (AMRAP)', 'To failure (AMRAP)'),
                      ),
                      selected: _toFailure,
                      onSelected: (value) => setState(() => _toFailure = value),
                    ),
                ],
              ),
            )
          : reserveField(targetReserve),
  ]);
}
