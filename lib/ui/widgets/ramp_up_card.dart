import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/ramp_up.dart';
import '../../domain/set_result.dart';
import 'target_weight_field.dart';

/// Serie rozgrzewkowe ćwiczenia.
///
/// Po wpisaniu ciężaru docelowego pokazuje wyliczone ciężary. Serie można
/// tylko odhaczyć: nie mają wyników ani RIR.
class RampUpCard extends StatelessWidget {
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

  /// Zapisuje ciężar docelowy. Może zgłosić błąd, który karta pokaże.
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final withBody = usesBodyweight;
    final body = withBody ? bodyWeightKg : null;
    final weights = switch ((targetWeight, body)) {
      (null, _) => null,
      (final target?, _) when !withBody => rampUp.weightsFor(target),
      (_, null) => null,
      (final target?, final body?) => rampUp.addedWeightsFor(
        target,
        bodyWeightKg: body,
        stepKg: stepKg,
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
                  TargetWeightField(
                    // Oba podpisy mieszczą się w jednym wierszu obok pola.
                    label: withBody
                        ? tr('Obciążenie', 'Added weight')
                        : tr('Ciężar docelowy', 'Target weight'),
                    value: targetWeight,
                    onChanged: onTargetChanged,
                    step: withBody ? stepKg : 2.5,
                    startValue: withBody ? 0 : rampUp.barKg ?? 20,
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
                ],
              ),
            ),
            for (final (index, set) in rampUp.sets.indexed)
              CheckboxListTile(
                value: isDone(index),
                onChanged: (_) => onToggle(index),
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
    final sides = perSide ? tr(' na stronę', ' per side') : '';
    // Stały ciężar nie czeka na docelowy.
    final fixed = switch (set.load) {
      KilogramLoad(:final kilograms) => kilograms,
      _ => null,
    };
    final withBody = usesBodyweight && (computed || fixed != null);
    final load = switch (weight ?? fixed) {
      null when withBody => tr(' · masa ciała', ' · body weight'),
      null => ' · ${set.load.label}',
      final double kilograms when withBody => tr(
        ' · masa ciała + ${formatWeight(kilograms)} kg',
        ' · body weight + ${formatWeight(kilograms)} kg',
      ),
      final double kilograms => ' × ${formatWeight(kilograms)} kg',
    };
    return '$reps$sides$load';
  }
}
