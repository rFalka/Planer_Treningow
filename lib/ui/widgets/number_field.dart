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

  void _change(double by) {
    final current = parseNumber(controller.text);
    final next = current == null ? startValue : current + by;
    controller.text = formatWeight(next < 0 ? 0 : next);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        Row(
          children: [
            IconButton(
              onPressed: () => _change(-step),
              tooltip: '$label: mniej',
              icon: const Icon(Icons.remove),
            ),
            Expanded(
              child: Semantics(
                label: label,
                child: TextField(
                  controller: controller,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: decimal,
                  ),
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
        ),
      ],
    );
  }
}

/// Czyta liczbę wpisaną z przecinkiem lub kropką; `null`, gdy to nie liczba.
double? parseNumber(String text) =>
    double.tryParse(text.trim().replaceFirst(',', '.'));
