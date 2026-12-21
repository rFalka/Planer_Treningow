import 'package:material_ui/material_ui.dart';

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
      '± ${value.toStringAsFixed(1).replaceFirst('.', ',')} powt.';

  String get _verdict {
    final difference =
        comparison.classicErrorReps - comparison.experimentalErrorReps;
    if (difference.abs() < _tie) return 'Na razie bez wyraźnej różnicy.';
    return difference > 0
        ? 'Eksperymentalny myli się mniej.'
        : 'Klasyczny myli się mniej.';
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
            Text('Trafność modeli $scope', style: theme.textTheme.titleMedium),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Klasyczny',
                    value: _reps(comparison.classicErrorReps),
                  ),
                ),
                Expanded(
                  child: StatTile(
                    label: 'Eksperymentalny',
                    value: _reps(comparison.experimentalErrorReps),
                  ),
                ),
              ],
            ),
            Text(
              '$_verdict Przed każdym treningiem z wpisanym RIR oba modele '
              'przewidywały, ile powtórzeń z RIR wyjdzie przy użytym '
              'ciężarze. Średni błąd z ${comparison.count} treningów.',
              style: muted,
            ),
          ],
        ),
      ),
    );
  }
}
