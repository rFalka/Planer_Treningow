import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/formatting.dart';
import '../../domain/ramp_up.dart';
import '../../domain/set_result.dart';
import 'number_field.dart';

/// Serie rozgrzewkowe ćwiczenia.
///
/// Po wpisaniu ciężaru docelowego pokazuje wyliczone ciężary. Serie można
/// tylko odhaczyć: nie mają wyników ani RIR.
class RampUpCard extends StatefulWidget {
  const RampUpCard({
    super.key,
    required this.rampUp,
    required this.perSide,
    required this.targetWeight,
    required this.isDone,
    required this.onTargetChanged,
    required this.onToggle,
  });

  final RampUp rampUp;
  final bool perSide;
  final double? targetWeight;
  final bool Function(int setIndex) isDone;

  /// Zapisuje ciężar docelowy. Może zgłosić [AppException], który karta pokaże.
  final void Function(double? kilograms) onTargetChanged;
  final void Function(int setIndex) onToggle;

  @override
  State<RampUpCard> createState() => _RampUpCardState();
}

class _RampUpCardState extends State<RampUpCard> {
  late final _target = TextEditingController(
    text: switch (widget.targetWeight) {
      final weight? => formatWeight(weight),
      null => '',
    },
  );
  String? _error;

  @override
  void initState() {
    super.initState();
    _target.addListener(_updateTarget);
  }

  /// Ciężar docelowy może przyjść z zewnątrz, np. podpowiedź z poprzedniego
  /// treningu wczytana po otwarciu karty.
  @override
  void didUpdateWidget(RampUpCard old) {
    super.didUpdateWidget(old);
    final target = widget.targetWeight;
    if (target != old.targetWeight &&
        target != null &&
        parseNumber(_target.text) != target) {
      _target.text = formatWeight(target);
    }
  }

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  void _updateTarget() {
    final target = parseNumber(_target.text);
    // Kontroler zgłasza też samo przesunięcie kursora.
    if (target == widget.targetWeight && _error == null) return;
    String? error;
    try {
      widget.onTargetChanged(target);
    } on AppException catch (exception) {
      widget.onTargetChanged(null);
      error = exception.message;
    }
    setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rampUp = widget.rampUp;
    final target = widget.targetWeight;
    final weights = target == null ? null : rampUp.weightsFor(target);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Text(
                    'Serie rozgrzewkowe',
                    style: theme.textTheme.titleMedium,
                  ),
                  // Krótki podpis mieści się w jednym wierszu obok pola,
                  // a jednostkę podaje podpowiedź w pustym polu.
                  NumberField(
                    label: 'Ciężar docelowy',
                    hint: 'kg',
                    controller: _target,
                    step: 2.5,
                    startValue: rampUp.barKg ?? 20,
                    decimal: true,
                  ),
                  if (_error case final error?)
                    Text(
                      error,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                ],
              ),
            ),
            for (final (index, set) in rampUp.sets.indexed)
              CheckboxListTile(
                value: widget.isDone(index),
                onChanged: (_) => widget.onToggle(index),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                visualDensity: const VisualDensity(vertical: -3),
                title: Text(
                  _describe(set, weights?[index]),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Np. „6 powt. × 35 kg”, a bez wyliczonego ciężaru „4 powt. · masa ciała”.
  String _describe(RampSet set, double? weight) {
    final reps = Measure.reps.format(set.reps);
    final perSide = widget.perSide ? ' na stronę' : '';
    final load = weight == null
        ? ' · ${set.load.label}'
        : ' × ${formatWeight(weight)} kg';
    return '$reps$perSide$load';
  }
}
