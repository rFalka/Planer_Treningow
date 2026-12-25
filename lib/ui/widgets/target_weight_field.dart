import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/formatting.dart';
import 'number_field.dart';

/// Ciężar, z którego liczą się inne serie: rozgrzewkowe albo te w drodze do
/// top setu.
class TargetWeightField extends StatefulWidget {
  const TargetWeightField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.step,
    required this.startValue,
    this.title,
  });

  final String label;

  /// Opis obok pola zamiast samego podpisu.
  final Widget? title;

  /// `null`, dopóki ćwiczący go nie poda.
  final double? value;

  /// Zapisuje ciężar. Może zgłosić [AppException], który pole pokaże.
  final void Function(double? kilograms) onChanged;
  final double step;

  /// Wartość po pierwszym naciśnięciu przycisku w pustym polu.
  final double startValue;

  @override
  State<TargetWeightField> createState() => _TargetWeightFieldState();
}

class _TargetWeightFieldState extends State<TargetWeightField> {
  late final _text = TextEditingController(
    text: switch (widget.value) {
      final weight? => formatWeight(weight),
      null => '',
    },
  );
  String? _error;

  @override
  void initState() {
    super.initState();
    _text.addListener(_update);
  }

  /// Ciężar może przyjść z zewnątrz, np. podpowiedź z poprzedniego treningu
  /// wczytana po otwarciu ekranu.
  @override
  void didUpdateWidget(TargetWeightField old) {
    super.didUpdateWidget(old);
    final value = widget.value;
    if (value != old.value &&
        value != null &&
        parseNumber(_text.text) != value) {
      _text.text = formatWeight(value);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _update() {
    final value = parseNumber(_text.text);
    // Kontroler zgłasza też samo przesunięcie kursora.
    if (value == widget.value && _error == null) return;
    String? error;
    try {
      widget.onChanged(value);
    } on AppException catch (exception) {
      widget.onChanged(null);
      error = exception.message;
    }
    setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      NumberField(
        label: widget.label,
        title: widget.title,
        // Jednostkę podaje podpowiedź w pustym polu.
        hint: 'kg',
        controller: _text,
        step: widget.step,
        startValue: widget.startValue,
        decimal: true,
      ),
      if (_error case final error?)
        Text(
          error,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ],
  );
}
