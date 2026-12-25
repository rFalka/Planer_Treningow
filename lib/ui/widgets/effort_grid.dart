import 'package:material_ui/material_ui.dart';

import '../../domain/effort_scale.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/percent_table.dart';
import 'choice_pill.dart';

/// Siatka: powtórzenia w wierszach, zapas albo RPE w kolumnach, a w polach
/// procent 1RM i ciężar. Im cięższe pole, tym mocniejsze tło.
class EffortGrid extends StatelessWidget {
  const EffortGrid({
    super.key,
    required this.oneRepMaxKg,
    required this.unit,
    required this.onUnitChanged,
  });

  /// `null`, gdy go nie podano; wtedy są same procenty.
  final double? oneRepMaxKg;
  final EffortUnit unit;
  final ValueChanged<EffortUnit> onUnitChanged;

  static const _mostReps = 12;
  static const _mostReserve = 4;

  /// Najmocniejsze tło nie może utrudniać czytania liczby.
  static const _strongest = 0.42;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                tr('Zapas po serii', 'Effort of the set'),
                style: theme.textTheme.titleMedium,
              ),
            ),
            for (final choice in EffortUnit.values.reversed)
              ChoicePill(
                label: choice.label,
                isSelected: choice == unit,
                background: theme.colorScheme.surfaceContainerHighest,
                onTap: () => onUnitChanged(choice),
              ),
          ],
        ),
        Table(
          columnWidths: const {0: FixedColumnWidth(44)},
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(
              children: [
                Text(tr('Powt.', 'Reps'), style: header),
                for (var reserve = 0; reserve <= _mostReserve; reserve++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      _nameOf(reserve),
                      textAlign: TextAlign.center,
                      style: header,
                    ),
                  ),
              ],
            ),
            for (var reps = 1; reps <= _mostReps; reps++)
              TableRow(
                children: [
                  Text('$reps', style: theme.textTheme.titleMedium),
                  for (var reserve = 0; reserve <= _mostReserve; reserve++)
                    _cell(theme, reps, reserve),
                ],
              ),
          ],
        ),
      ],
    );
  }

  /// Np. „RIR 2” albo „RPE 8”.
  String _nameOf(int reserve) => switch (unit) {
    EffortUnit.rir => 'RIR $reserve',
    EffortUnit.rpe => 'RPE ${10 - reserve}',
  };

  Widget _cell(ThemeData theme, int reps, int reserve) {
    final colors = theme.colorScheme;
    final share = shareForReps(reps, reserve: reserve);
    final percent = '${(share * 100).round()}%';
    final weight = switch (oneRepMaxKg) {
      final max? => formatEstimatedWeight(max * share),
      null => null,
    };
    // Od najlżejszego pola siatki do 100%.
    final lightest = shareForReps(_mostReps, reserve: _mostReserve);
    final strength = (share - lightest) / (1 - lightest);
    return Semantics(
      label: [
        formatReps(reps),
        _nameOf(reserve),
        percent,
        if (weight != null) '$weight kg',
      ].join(', '),
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.all(1.5),
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: 0.04 + _strongest * strength),
          borderRadius: BorderRadius.circular(8),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Text(
                percent,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (weight != null)
                Text(
                  weight,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
