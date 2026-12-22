import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../../domain/language.dart';
import 'circle_button.dart';

/// Pole liczbowe z przyciskami − i +, wygodnymi w trakcie treningu.
///
/// Zwykłe mieści się w jednym wierszu. Duże ([NumberField.large]) to osobna
/// karta z liczbą czytelną z daleka.
class NumberField extends StatelessWidget {
  const NumberField({
    super.key,
    required this.label,
    required this.controller,
    this.step = 1,
    this.startValue = 0,
    this.hint,
    this.decimal = false,
  }) : _isLarge = false;

  const NumberField.large({
    super.key,
    required this.label,
    required this.controller,
    this.step = 1,
    this.startValue = 0,
    this.hint = '–',
    this.decimal = false,
  }) : _isLarge = true;

  final String label;
  final TextEditingController controller;

  /// O ile zmieniają wartość przyciski.
  final double step;

  /// Wartość po pierwszym naciśnięciu przycisku w pustym polu.
  final double startValue;

  final String? hint;
  final bool decimal;
  final bool _isLarge;

  static const _inputWidth = 88.0;

  /// Na węższych ekranach duża liczba jest mniejsza, żeby zmieścić „102,5”.
  static const _narrowScreen = 360.0;

  void _change(double by) {
    final current = parseNumber(controller.text);
    final next = current == null ? startValue : current + by;
    controller.text = formatWeight(next < 0 ? 0 : next);
  }

  @override
  Widget build(BuildContext context) =>
      _isLarge ? _card(context) : _row(context);

  Widget _row(BuildContext context) => Row(
    spacing: 6,
    children: [
      Expanded(
        // Ten sam krój co wiersze listy, np. serie rozgrzewkowe pod polem.
        child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
      ),
      _less(context, 44),
      // Stała szerokość: na wąskim telefonie ma się zmieścić np. „102,5”.
      SizedBox(
        width: _inputWidth,
        child: _input(
          style: Theme.of(context).textTheme.titleLarge,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          fill: Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
      ),
      _more(context, 44),
    ],
  );

  Widget _card(BuildContext context) {
    final theme = Theme.of(context);
    final styles = theme.textTheme;
    final isNarrow = MediaQuery.sizeOf(context).width < _narrowScreen;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Row(
          children: [
            _less(context, 52),
            Expanded(
              child: Column(
                children: [
                  _input(
                    style: isNarrow
                        ? styles.displaySmall
                        : styles.displayMedium,
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: styles.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            _more(context, 52),
          ],
        ),
      ),
    );
  }

  Widget _input({
    required TextStyle? style,
    required EdgeInsetsGeometry contentPadding,
    Color? fill,
  }) => Semantics(
    label: label,
    child: TextField(
      controller: controller,
      onTap: () => selectAll(controller),
      textAlign: TextAlign.center,
      style: style,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          decimal ? RegExp('[0-9.,]') : RegExp('[0-9]'),
        ),
      ],
      decoration: InputDecoration(
        hintText: hint,
        filled: fill != null,
        fillColor: fill,
        isDense: true,
        contentPadding: contentPadding,
        enabledBorder: fill == null ? InputBorder.none : null,
        focusedBorder: fill == null ? InputBorder.none : null,
      ),
    ),
  );

  Widget _less(BuildContext context, double size) => CircleButton(
    icon: Icons.remove_rounded,
    tooltip: tr('$label: mniej', '$label: less'),
    size: size,
    background: Theme.of(context).colorScheme.surfaceContainerHighest,
    onPressed: () => _change(-step),
  );

  Widget _more(BuildContext context, double size) => CircleButton(
    icon: Icons.add_rounded,
    tooltip: tr('$label: więcej', '$label: more'),
    size: size,
    background: Theme.of(context).colorScheme.surfaceContainerHighest,
    onPressed: () => _change(step),
  );
}

/// Zaznacza całą liczbę po kliknięciu pola. Wpisana cyfra zastępuje wtedy
/// starą wartość, zamiast dopisać się do niej i zrobić z 3 serii 23.
void selectAll(TextEditingController controller) => controller.selection =
    TextSelection(baseOffset: 0, extentOffset: controller.text.length);

/// Czyta liczbę wpisaną z przecinkiem lub kropką; `null`, gdy to nie liczba.
double? parseNumber(String text) =>
    double.tryParse(text.trim().replaceFirst(',', '.'));
