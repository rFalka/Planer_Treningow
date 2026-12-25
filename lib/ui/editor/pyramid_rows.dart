import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/list_editing.dart';
import '../../domain/set_pattern/pyramid_draft.dart';
import '../../domain/set_pattern/set_pattern.dart';
import '../protocol/unit_menu.dart';
import '../protocol/value_cell.dart';
import '../theme.dart';
import '../widgets/draggable_rows.dart';
import '../widgets/pyramid_shape.dart';

/// Serie piramidy w kreatorze, każda w wierszu z powtórzeniami, procentem top
/// setu i RIR. Kolejność w każdej części zmienia się przez przytrzymanie
/// i przesunięcie.
class PyramidRows extends StatefulWidget {
  const PyramidRows({super.key, required this.draft, required this.onChanged});

  final PyramidDraft draft;
  final ValueChanged<PyramidDraft> onChanged;

  @override
  State<PyramidRows> createState() => _PyramidRowsState();
}

class _PyramidRowsState extends State<PyramidRows> {
  /// Dopiero co dodana seria, w której od razu się pisze.
  Object? _added;

  PyramidDraft get _draft => widget.draft;

  static const _gap = SizedBox(width: 8);

  /// Nowa seria z RIR takim jak sąsiednia, żeby nie wpisywać go za każdym
  /// razem.
  PatternSetDraft _newSet(List<PatternSetDraft> sets) {
    final set = PatternSetDraft(reserve: sets.lastOrNull?.reserve ?? '');
    _added = set.id;
    // Tylko raz: przestawiony wiersz powstaje na nowo i znów otworzyłby
    // klawiaturę.
    WidgetsBinding.instance.addPostFrameCallback((_) => _added = null);
    return set;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (:before, :top, :after) = (
      before: _draft.before,
      top: _draft.top,
      after: _draft.after,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
              child: PyramidShape(_draft.shares, topIndex: before.length),
            ),
            _header(theme),
            _section(
              theme,
              title: tr('W drodze do top setu', 'On the way up'),
              sets: before,
              onChanged: (sets) =>
                  widget.onChanged(_draft.copyWith(before: sets)),
            ),
            const SizedBox(),
            _caption(theme, 'Top set'),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(width: DragHandle.width),
                ..._cells(
                  theme,
                  top,
                  label: 'Top set',
                  onChanged: (set) =>
                      widget.onChanged(_draft.copyWith(top: set)),
                  hasPercent: false,
                ),
                const SizedBox(width: RemoveButton.width),
              ],
            ),
            _section(
              theme,
              title: tr('Po top secie', 'After the top set'),
              sets: after,
              onChanged: (sets) =>
                  widget.onChanged(_draft.copyWith(after: sets)),
            ),
          ],
        ),
      ),
    );
  }

  static TextStyle? _muted(ThemeData theme) => theme.textTheme.bodySmall
      ?.copyWith(color: theme.colorScheme.onSurfaceVariant);

  /// Podpisy kolumn, żeby same liczby nie wymagały zgadywania.
  Widget _header(ThemeData theme) {
    Widget column(String text) => Expanded(
      child: Text(text, textAlign: TextAlign.center, style: _muted(theme)),
    );
    return Row(
      children: [
        const SizedBox(width: DragHandle.width),
        column(tr('Powtórzenia', 'Reps')),
        _gap,
        column(tr('% top setu', '% of top set')),
        _gap,
        column('RIR'),
        const SizedBox(width: RemoveButton.width),
      ],
    );
  }

  static Widget _caption(ThemeData theme, String title) => Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Text(title, style: theme.textTheme.titleSmall),
  );

  Widget _section(
    ThemeData theme, {
    required String title,
    required List<PatternSetDraft> sets,
    required ValueChanged<List<PatternSetDraft>> onChanged,
  }) {
    final canAdd = _draft.setCount < Pyramid.maxSets;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          children: [
            Expanded(child: _caption(theme, title)),
            TextButton.icon(
              onPressed: canAdd
                  ? () => onChanged(sets.withAdded(_newSet(sets)))
                  : null,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(
                tr('Seria', 'Set'),
                semanticsLabel: tr(
                  'Dodaj serię: ${title.toLowerCase()}',
                  'Add a set: ${title.toLowerCase()}',
                ),
              ),
            ),
          ],
        ),
        if (sets.isNotEmpty)
          DraggableRows(
            items: sets,
            idOf: (set) => set.id,
            onChanged: onChanged,
            itemBuilder: (context, index) {
              final label = tr(
                '$title, seria ${index + 1}',
                '$title, set ${index + 1}',
              );
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const DragHandle(),
                  ..._cells(
                    theme,
                    sets[index],
                    label: label,
                    onChanged: (set) =>
                        onChanged(sets.withReplaced(index, set)),
                  ),
                  RemoveButton(
                    label: label,
                    onPressed: () => onChanged(sets.without(index)),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }

  List<Widget> _cells(
    ThemeData theme,
    PatternSetDraft set, {
    required String label,
    required ValueChanged<PatternSetDraft> onChanged,
    bool hasPercent = true,
  }) => [
    Expanded(
      child: ValueCell(
        label: tr('$label: powtórzenia', '$label: reps'),
        text: set.reps,
        onChanged: (reps) => onChanged(set.copyWith(reps: reps)),
        check: PatternSetDraft.readReps,
        isRange: true,
        isFollowed: hasPercent,
        autofocus: set.id == _added,
      ),
    ),
    _gap,
    Expanded(
      child: hasPercent
          ? ValueCell(
              label: tr('$label: % top setu', '$label: % of the top set'),
              text: set.percent,
              onChanged: (percent) => onChanged(set.copyWith(percent: percent)),
              check: PatternSetDraft.readShare,
              isDecimal: true,
              suffix: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text('%', style: _muted(theme)),
              ),
            )
          : SizedBox(
              height: ValueCell.height,
              child: Center(
                child: Text(
                  '100%',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
    ),
    _gap,
    Expanded(child: _reserveMenu(theme, set, label, onChanged)),
  ];

  static String _nameReserve(String reserve) => switch (reserve) {
    '' => tr('bez RIR', 'no RIR'),
    'A' => tr('do upadku (AMRAP)', 'to failure (AMRAP)'),
    _ => 'RIR $reserve',
  };

  Widget _reserveMenu(
    ThemeData theme,
    PatternSetDraft set,
    String label,
    ValueChanged<PatternSetDraft> onChanged,
  ) => Container(
    constraints: const BoxConstraints(minHeight: ValueCell.height),
    decoration: BoxDecoration(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(fieldRadius),
    ),
    child: UnitMenu(
      value: set.reserve,
      values: [
        '',
        for (
          var reserve = 0;
          reserve <= math.max(5, int.tryParse(set.reserve) ?? 0);
          reserve++
        )
          '$reserve',
        'A',
      ],
      labelOf: (reserve) => reserve.isEmpty ? '–' : reserve,
      nameOf: _nameReserve,
      tooltip: '$label: ${_nameReserve(set.reserve)}',
      isWide: true,
      onSelected: (reserve) => onChanged(set.copyWith(reserve: reserve)),
    ),
  );
}
