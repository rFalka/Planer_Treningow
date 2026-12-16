import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';

/// Pole liczbowe z przyciskami − i +, wygodnymi w trakcie treningu.
class NumberField extends StatelessWidget {
  const NumberField({
    super.key,
    required this.label,
    required this.controller,
    this.step = 1,
    this.startValue = 0,
    this.hint,
    this.decimal = false,
  });

  final String label;
  final TextEditingController controller;

  /// O ile zmieniają wartość przyciski.
  final double step;

  /// Wartość po pierwszym naciśnięciu przycisku w pustym polu.
  final double startValue;

  final String? hint;
  final bool decimal;

  static const _inputWidth = 88.0;

  void _change(double by) {
    final current = parseNumber(controller.text);
    final next = current == null ? startValue : current + by;
    controller.text = formatWeight(next < 0 ? 0 : next);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
        IconButton(
          onPressed: () => _change(-step),
          tooltip: '$label: mniej',
          icon: const Icon(Icons.remove),
        ),
        // Stała szerokość: na wąskim telefonie ma się zmieścić np. „102,5”.
        SizedBox(
          width: _inputWidth,
          child: Semantics(
            label: label,
            child: TextField(
              controller: controller,
              onTap: () => selectAll(controller),
              textAlign: TextAlign.center,
              keyboardType: TextInputType.numberWithOptions(decimal: decimal),
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  decimal ? RegExp('[0-9.,]') : RegExp('[0-9]'),
                ),
              ],
              decoration: InputDecoration(hintText: hint),
            ),
          ),
        ),
        IconButton(
          onPressed: () => _change(step),
          tooltip: '$label: więcej',
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

/// Zaznacza całą liczbę po kliknięciu pola. Wpisana cyfra zastępuje wtedy
/// starą wartość, zamiast dopisać się do niej i zrobić z 3 serii 23.
void selectAll(TextEditingController controller) => controller.selection =
    TextSelection(baseOffset: 0, extentOffset: controller.text.length);

/// Czyta liczbę wpisaną z przecinkiem lub kropką; `null`, gdy to nie liczba.
double? parseNumber(String text) =>
    double.tryParse(text.trim().replaceFirst(',', '.'));
