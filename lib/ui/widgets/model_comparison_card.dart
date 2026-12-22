import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/strength_model.dart';
import 'stat_tile.dart';

/// Średni błąd obu modeli 1RM w przewidywaniu kolejnego treningu.
class ModelComparisonCard extends StatelessWidget {
  const ModelComparisonCard({
    super.key,
    required this.comparison,
    required this.scope,
  });

  final ModelComparison comparison;

  /// Czego dotyczy porównanie, np. „w tym ćwiczeniu”.
  final String scope;

  /// Różnica w powtórzeniach, poniżej której modele uznaje się za równe.
  static const _tie = 0.2;

  static String _reps(double value) =>
      '± ${formatReps(value.toStringAsFixed(1).replaceFirst('.', decimalSeparator))}';

  String get _verdict {
    final difference =
        comparison.classicErrorReps - comparison.experimentalErrorReps;
    if (difference.abs() < _tie) {
      return tr(
        'Na razie bez wyraźnej różnicy.',
        'No clear difference so far.',
      );
    }
    return difference > 0
        ? tr(
            'Eksperymentalny myli się mniej.',
            'The experimental model is closer.',
          )
        : tr('Klasyczny myli się mniej.', 'The classic model is closer.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Text(
              tr('Trafność modeli $scope', 'Model accuracy $scope'),
              style: theme.textTheme.titleMedium,
            ),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: tr('Klasyczny', 'Classic'),
                    value: _reps(comparison.classicErrorReps),
                  ),
                ),
                Expanded(
                  child: StatTile(
                    label: tr('Eksperymentalny', 'Experimental'),
                    value: _reps(comparison.experimentalErrorReps),
                  ),
                ),
              ],
            ),
            Text(
              tr(
                '$_verdict Przed każdym treningiem z wpisanym RIR oba modele '
                    'przewidywały, ile powtórzeń z RIR wyjdzie przy użytym '
                    'ciężarze. Średni błąd z ${comparison.count} treningów.',
                '$_verdict Before every workout with RIR entered, both '
                    'models predicted how many reps, RIR included, you would '
                    'get at the weight you used. Average error over '
                    '${comparison.count} workouts.',
              ),
              style: muted,
            ),
          ],
        ),
      ),
    );
  }
}
