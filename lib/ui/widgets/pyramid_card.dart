import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/set_pattern/set_pattern.dart';
import '../../domain/set_result.dart';
import '../formatting.dart' show keepUnits;
import '../protocol/value_cell.dart';
import 'target_weight_field.dart';

/// Cała piramida naraz: zrobione serie z wynikami, bieżąca i te, które
/// zostały, z wyliczonym ciężarem. Tło wiersza jest tym dłuższe, im większy
/// ciężar serii.
class PyramidCard extends StatelessWidget {
  const PyramidCard({
    super.key,
    required this.exercise,
    required this.results,
    required this.onUndo,
    this.side,
    this.targetWeight,
    this.onTargetChanged,
    this.bodyWeightKg = 0,
  });

  final StrengthExercise exercise;
  final List<SetResult> results;

  /// Cofa ostatni wynik.
  final VoidCallback onUndo;

  /// Strona, której ciężar pokazują następne serie.
  final Side? side;

  /// Planowany ciężar top setu.
  final double? targetWeight;

  /// Zmienia ciężar top setu w jego wierszu; `null`, gdy zmienia się go gdzie
  /// indziej.
  final void Function(double? kilograms)? onTargetChanged;
  final double bodyWeightKg;

  @override
  Widget build(BuildContext context) {
    final current = exercise.setsIn(results);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var set = 0; set < exercise.sets; set++) ...[
            if (set > 0) const Divider(),
            ..._rowsOf(context, set, isCurrent: set == current),
          ],
        ],
      ),
    );
  }

  List<Widget> _rowsOf(
    BuildContext context,
    int set, {
    required bool isCurrent,
  }) {
    final done = [
      for (final (index, result) in results.indexed)
        if (results.setOf(index) == set) (index: index, result: result),
    ];
    return [
      for (final (:index, :result) in done)
        _Row(
          share: exercise.shareFor(set),
          isTop: _isTop(set),
          state: _RowState.done,
          number: set + 1,
          title: result.summary,
          note: result.side?.label,
          trailing: index == results.length - 1
              ? IconButton(
                  onPressed: onUndo,
                  tooltip: tr('Cofnij serię', 'Undo set'),
                  icon: const Icon(Icons.undo_rounded),
                )
              : null,
        ),
      if (done.isEmpty || isCurrent)
        _Row(
          share: exercise.shareFor(set),
          isTop: _isTop(set),
          state: isCurrent ? _RowState.current : _RowState.next,
          number: set + 1,
          title: _goalOf(set),
          note: _noteOf(set),
          field: switch (onTargetChanged) {
            final onChanged? when _isTop(set) && !isCurrent => _topField(
              Theme.of(context),
              set,
              onChanged,
            ),
            _ => null,
          },
        ),
    ];
  }

  /// Ciężar top setu do zmiany. Powtórzenia i RIR stoją obok niego, a gdy
  /// wiersz jest za wąski, nad nim.
  Widget _topField(
    ThemeData theme,
    int set,
    void Function(double? kilograms) onChanged,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final isNarrow = isNarrowRow(context, constraints.maxWidth);
      final goal = [
        Text(
          formatReps(exercise.repsFor(set)),
          style: theme.textTheme.bodyLarge,
        ),
        Text(
          _noteOf(set),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isNarrow)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: goal,
            ),
          TargetWeightField(
            label: tr('Ciężar top setu', 'Top set weight'),
            title: isNarrow
                ? const SizedBox()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: goal,
                  ),
            value: targetWeight,
            onChanged: onChanged,
            step: exercise.weightStepKg,
            startValue: 20,
          ),
        ],
      );
    },
  );

  bool _isTop(int set) => exercise.placeOf(set) == SetPlace.top;

  /// Np. „5 powt. × 75 kg”, a bez znanego ciężaru „5 powt.”.
  String _goalOf(int set) {
    final reps = formatReps(exercise.repsFor(set));
    final kilograms = exercise.loadAfter(
      results,
      set,
      targetKg: targetWeight,
      side: side,
      bodyWeightKg: bodyWeightKg,
    );
    return kilograms == null ? reps : '$reps × ${formatWeight(kilograms)} kg';
  }

  /// Np. „75% · RIR 5”.
  String _noteOf(int set) => [
    if (_isTop(set)) 'top set' else '${formatPercent(exercise.shareFor(set))}%',
    if (exercise.isAmrapSet(set))
      'AMRAP'
    else if (exercise.reserveForSet(set) case final reserve?)
      'RIR $reserve',
  ].join(' · ');
}

enum _RowState { done, current, next }

class _Row extends StatelessWidget {
  const _Row({
    required this.share,
    required this.isTop,
    required this.state,
    required this.number,
    required this.title,
    this.note,
    this.trailing,
    this.field,
  });

  final double share;
  final bool isTop;
  final _RowState state;
  final int number;
  final String title;
  final String? note;
  final Widget? trailing;

  /// Zastępuje opis, gdy w wierszu coś się wpisuje.
  final Widget? field;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDone = state == _RowState.done;
    final base = isDone ? colors.secondary : colors.primary;
    return Stack(
      children: [
        Positioned.fill(
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: share,
            child: ColoredBox(color: base.withValues(alpha: isTop ? 0.2 : 0.1)),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: EdgeInsets.fromLTRB(14, 4, trailing == null ? 16 : 6, 4),
            child: Row(
              spacing: 12,
              children: [
                SizedBox(width: 24, child: Center(child: _mark(theme, base))),
                if (field case final field?)
                  Expanded(child: field)
                else ...[
                  Expanded(
                    child: Text(
                      keepUnits(title),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: state == _RowState.current
                            ? FontWeight.w700
                            : null,
                      ),
                    ),
                  ),
                  if (note case final note?)
                    // Przy dużym tekście zawija się, zamiast zabrać miejsce
                    // na wynik.
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: Text(
                        keepUnits(note),
                        textAlign: TextAlign.end,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ?trailing,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _mark(ThemeData theme, Color color) => switch (state) {
    _RowState.done => Icon(
      Icons.check_circle_rounded,
      color: color,
      semanticLabel: tr('Seria $number, zrobiona', 'Set $number, done'),
    ),
    _RowState.current => Icon(
      Icons.play_circle_rounded,
      color: color,
      semanticLabel: tr('Seria $number, teraz', 'Set $number, now'),
    ),
    _RowState.next => Text(
      '$number',
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    ),
  };
}
