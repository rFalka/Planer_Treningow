import 'package:material_ui/material_ui.dart';

import '../../domain/length_cell.dart';
import 'unit_menu.dart';
import 'value_cell.dart';

/// Komórka z długością odcinka: liczba, a za nią jednostka do zmiany.
class LengthField extends StatelessWidget {
  const LengthField({
    super.key,
    required this.label,
    required this.cell,
    required this.onChanged,
    this.isOptional = false,
    this.hasUnit = true,
    this.hint,
    this.isFollowed = false,
    this.autofocus = false,
  });

  final String label;
  final LengthCell cell;
  final ValueChanged<LengthCell> onChanged;

  /// Czy pusta długość jest w porządku, np. gdy nie ma przerwy.
  final bool isOptional;

  /// Czy pokazać jednostkę; w piramidzie stoi raz, za wszystkimi komórkami.
  final bool hasUnit;
  final String? hint;

  /// Czy zaraz za nią jest następna komórka do pisania.
  final bool isFollowed;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => ValueCell(
    label: label,
    text: cell.text,
    onChanged: (text) => onChanged(cell.withText(text)),
    check: (text) {
      final entered = cell.withText(text);
      if (!(isOptional && entered.isEmpty)) entered.read();
    },
    onLeft: () {
      final tidied = cell.tidied;
      if (tidied.text != cell.text) onChanged(tidied);
    },
    hint: hint,
    isDecimal: true,
    isFollowed: isFollowed,
    autofocus: autofocus,
    suffix: hasUnit
        ? UnitButton(
            unit: cell.unit,
            onSelected: (unit) => onChanged(cell.withUnit(unit)),
          )
        : null,
  );
}

/// Jednostka długości do zmiany.
class UnitButton extends StatelessWidget {
  const UnitButton({super.key, required this.unit, required this.onSelected});

  final LengthUnit unit;
  final ValueChanged<LengthUnit> onSelected;

  @override
  Widget build(BuildContext context) => UnitMenu(
    value: unit,
    values: LengthUnit.values,
    labelOf: (unit) => unit.label,
    nameOf: (unit) => unit.fullName,
    onSelected: onSelected,
  );
}
