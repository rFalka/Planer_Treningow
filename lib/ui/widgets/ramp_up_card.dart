import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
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
    this.usesBodyweight = false,
    this.bodyWeightKg,
    this.stepKg = 2.5,
  });

  final RampUp rampUp;
  final bool perSide;
  final double? targetWeight;
  final bool Function(int setIndex) isDone;

  /// Zapisuje ciężar docelowy. Może zgłosić [AppException], który karta pokaże.
  final void Function(double? kilograms) onTargetChanged;
  final void Function(int setIndex) onToggle;

  /// Ćwiczenie z masą ciała: cel to obciążenie, a procenty liczą się od masy
  /// ciała z obciążeniem.
  final bool usesBodyweight;

  /// Masa ciała z dnia treningu; `null`, dopóki jej nie podano.
  final double? bodyWeightKg;

  /// Skok, do którego zaokrągla się obciążenie przy masie ciała.
  final double stepKg;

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
    final withBody = widget.usesBodyweight;
    final body = withBody ? widget.bodyWeightKg : null;
    final weights = switch ((target, body)) {
      (null, _) => null,
      (final target?, _) when !withBody => rampUp.weightsFor(target),
      (_, null) => null,
      (final target?, final body?) => rampUp.addedWeightsFor(
        target,
        bodyWeightKg: body,
        stepKg: widget.stepKg,
      ),
    };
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
                    tr('Serie rozgrzewkowe', 'Warm-up sets'),
                    style: theme.textTheme.titleMedium,
                  ),
                  // Krótki podpis mieści się w jednym wierszu obok pola,
                  // a jednostkę podaje podpowiedź w pustym polu.
                  NumberField(
                    // Oba podpisy mieszczą się w jednym wierszu obok pola.
                    label: withBody
                        ? tr('Obciążenie', 'Added weight')
                        : tr('Ciężar docelowy', 'Target weight'),
                    hint: 'kg',
                    controller: _target,
                    step: withBody ? widget.stepKg : 2.5,
                    startValue: withBody ? 0 : rampUp.barKg ?? 20,
                    decimal: true,
                  ),
                  if (body != null)
                    Text(
                      tr(
                        'Procenty liczą się od masy ciała '
                            '(${formatWeight(body)} kg) razem z obciążeniem.',
                        'Percentages are of body weight (${formatWeight(body)} kg) '
                            'plus added weight.',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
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
                  _describe(set, weights?[index], computed: weights != null),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Np. „6 powt. × 35 kg”, a bez wyliczonego ciężaru „4 powt. · masa ciała”.
  /// W ćwiczeniu z masą ciała „3 powt. · masa ciała + 12,5 kg”.
  String _describe(RampSet set, double? weight, {required bool computed}) {
    final reps = Measure.reps.format(set.reps);
    final perSide = widget.perSide ? tr(' na stronę', ' per side') : '';
    // Stały ciężar nie czeka na docelowy.
    final fixed = switch (set.load) {
      KilogramLoad(:final kilograms) => kilograms,
      _ => null,
    };
    final withBody = widget.usesBodyweight && (computed || fixed != null);
    final load = switch (weight ?? fixed) {
      null when withBody => tr(' · masa ciała', ' · body weight'),
      null => ' · ${set.load.label}',
      final double kilograms when withBody => tr(
        ' · masa ciała + ${formatWeight(kilograms)} kg',
        ' · body weight + ${formatWeight(kilograms)} kg',
      ),
      final double kilograms => ' × ${formatWeight(kilograms)} kg',
    };
    return '$reps$perSide$load';
  }
}
