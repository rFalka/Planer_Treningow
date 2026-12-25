import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/set_result.dart';
import 'number_field.dart';
import 'reserve_chips.dart';

/// Wspólna część formularzy serii: ciężar, zapas, odczyt liczb i błąd.
///
/// Przycisk zapisu stoi poza formularzem, zawsze na dole ekranu, i wywołuje
/// [save]. Klasy pochodne mówią, jakie pola ma seria i jaki daje wynik.
abstract class SetEditorState<T extends StatefulWidget> extends State<T> {
  final weight = TextEditingController();
  final reserve = TextEditingController();
  String? _error;

  Exercise get exercise;
  int get setIndex;

  /// Wynik z pól. Zgłasza [ValidationException], gdy któreś jest puste albo
  /// błędne.
  SetResult readResult();

  void Function(SetResult result) get onSave;

  /// Wpisuje propozycję asystenta; `null` zostawia pole bez zmian.
  void fill({double? weightKg, int? reps}) => setState(() {
    if (weightKg != null) weight.text = formatWeight(weightKg);
  });

  /// Zostawia [done] pierwszych części, gdy zegar serii zatrzymano wcześniej.
  /// Zwykła seria nie ma części, więc nic nie zmienia.
  void keepParts(int done) {}

  void save() {
    try {
      onSave(readResult());
      setState(() => _error = null);
    } on AppException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  void dispose() {
    weight.dispose();
    reserve.dispose();
    super.dispose();
  }

  double read(TextEditingController controller, String label) =>
      parseNumber(controller.text) ??
      (throw ValidationException(
        tr('$label: wpisz liczbę.', '$label: enter a number.'),
      ));

  double? _readOptional(TextEditingController controller, String label) =>
      controller.text.trim().isEmpty ? null : read(controller, label);

  double? readWeight() => _readOptional(weight, tr('Ciężar', 'Weight'));

  int? readReserve() =>
      _readOptional(reserve, exercise.measure.reserveLabel)?.toInt();

  Widget weightField() => NumberField.large(
    // W ćwiczeniu z masą ciała wpisuje się tylko obciążenie.
    label: exercise.usesBodyweight
        ? tr('Obciążenie (kg)', 'Added weight (kg)')
        : tr('Ciężar (kg)', 'Weight (kg)'),
    controller: weight,
    step: exercise.weightStepKg,
    startValue: exercise.usesBodyweight ? exercise.weightStepKg : 20,
    decimal: true,
  );

  /// Cel RIR tej serii z planu; `null`, gdy plan go nie podaje.
  int? get targetReserve => exercise.reserveForSet(setIndex);

  /// RIR to kilka powtórzeń, więc wystarczą przyciski. SIR liczy się
  /// w sekundach i może być dowolny.
  bool get hasReserveChips =>
      exercise.measure == Measure.reps && (targetReserve ?? 0) <= 5;

  Widget reserveField(int? target) => hasReserveChips
      ? ReserveChips(
          label: exercise.measure.reserveLabel,
          target: target,
          isOpenEnded: setIndex < exercise.setsBeforeTop,
          value: int.tryParse(reserve.text),
          onChanged: (value) =>
              setState(() => reserve.text = value?.toString() ?? ''),
        )
      : NumberField.large(
          label: tr(
            '${exercise.measure.reserveLabel} (cel $target)',
            '${exercise.measure.reserveLabel} (target $target)',
          ),
          controller: reserve,
          startValue: target!.toDouble(),
        );

  /// Pola po kolei, z odstępami i błędem pod nimi.
  Widget column(List<Widget> fields) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      ...fields,
      if (_error case final error?)
        Text(
          error,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ],
  );
}
