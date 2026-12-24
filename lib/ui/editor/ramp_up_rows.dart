import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/list_editing.dart';
import '../../domain/ramp_up.dart';
import '../../domain/ramp_up_draft.dart';
import '../protocol/unit_menu.dart';
import '../protocol/value_cell.dart';
import '../theme.dart';
import '../widgets/draggable_rows.dart';
import 'paste_dialog.dart';

/// Serie rozgrzewkowe w kreatorze: każda w wierszu z powtórzeniami i ciężarem.
/// Kolejność zmienia się przez przytrzymanie i przesunięcie.
class RampUpRows extends StatefulWidget {
  const RampUpRows({
    super.key,
    required this.sets,
    required this.onChanged,
    required this.usesBodyweight,
  });

  final List<RampSetDraft> sets;
  final ValueChanged<List<RampSetDraft>> onChanged;

  /// Czy ćwiczenie robi się z masą ciała. Pierwsza seria jest wtedy bez
  /// obciążenia, a w pozostałych z samą sztangą.
  final bool usesBodyweight;

  @override
  State<RampUpRows> createState() => _RampUpRowsState();
}

class _RampUpRowsState extends State<RampUpRows> {
  /// Dopiero co dodana seria, w której od razu się pisze.
  Object? _added;

  List<RampSetDraft> get _sets => widget.sets;

  /// Następne serie są zwykle w procentach ciężaru docelowego.
  void _add() {
    final set = RampSetDraft(
      unit: _sets.isNotEmpty
          ? RampUnit.percent
          : widget.usesBodyweight
          ? RampUnit.bodyweight
          : RampUnit.bar,
    );
    _added = set.id;
    // Tylko raz: przestawiony wiersz powstaje na nowo i znów otworzyłby
    // klawiaturę.
    WidgetsBinding.instance.addPostFrameCallback((_) => _added = null);
    widget.onChanged(_sets.withAdded(set));
  }

  Future<void> _paste() async {
    final pasted = await showPasteDialog(
      context,
      title: tr('Wklej serie rozgrzewkowe', 'Paste warm-up sets'),
      explanation: tr(
        'Skopiuj je z planu tak, jak są zapisane. Zastąpią te z formularza.',
        'Copy them from the plan as they are written. They will replace the '
            'ones in the form.',
      ),
      hint: '10 reps bar, 6 reps @ 60% target, 3 reps @ 80% target',
      // Ciężar sztangi ma osobne pole.
      read: (text) => RampUp.parse(text, barKg: 20),
    );
    if (pasted == null || !mounted) return;
    widget.onChanged([for (final set in pasted.sets) RampSetDraft.of(set)]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              children: [
                // Tytuł w jednej linii z tytułami sąsiednich kart.
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    tr('Serie rozgrzewkowe', 'Warm-up sets'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                TextButton.icon(
                  onPressed: _paste,
                  icon: const Icon(Icons.content_paste_rounded, size: 20),
                  label: Text(tr('Wklej', 'Paste')),
                ),
              ],
            ),
            if (_sets.isNotEmpty) ...[
              _header(theme),
              DraggableRows(
                items: _sets,
                idOf: (set) => set.id,
                onChanged: widget.onChanged,
                itemBuilder: (context, index) => _row(theme, index),
              ),
            ],
            FilledButton.tonalIcon(
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('Dodaj serię rozgrzewkową', 'Add a warm-up set')),
            ),
          ],
        ),
      ),
    );
  }

  /// Podpisy kolumn, żeby same liczby nie wymagały zgadywania.
  Widget _header(ThemeData theme) {
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Row(
      children: [
        const SizedBox(width: DragHandle.width),
        Expanded(
          child: Text(
            tr('Powtórzenia', 'Reps'),
            textAlign: TextAlign.center,
            style: style,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            tr('Ciężar', 'Weight'),
            textAlign: TextAlign.center,
            style: style,
          ),
        ),
        const SizedBox(width: RemoveButton.width),
      ],
    );
  }

  Widget _row(ThemeData theme, int index) {
    final set = _sets[index];
    final label = tr(
      'Seria rozgrzewkowa ${index + 1}',
      'Warm-up set ${index + 1}',
    );
    void change(RampSetDraft set) =>
        widget.onChanged(_sets.withReplaced(index, set));
    final unit = UnitMenu(
      value: set.unit,
      values: RampUnit.values,
      labelOf: (unit) => unit.label,
      nameOf: (unit) => unit.fullName,
      isWide: !set.unit.hasNumber,
      onSelected: (unit) => change(set.copyWith(unit: unit)),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DragHandle(),
        Expanded(
          child: ValueCell(
            label: tr('$label: powtórzenia', '$label: reps'),
            text: set.reps,
            onChanged: (reps) => change(set.copyWith(reps: reps)),
            check: RampSetDraft.readReps,
            isFollowed: set.unit.hasNumber,
            autofocus: set.id == _added,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: set.unit.hasNumber
              ? ValueCell(
                  label: tr('$label: ciężar', '$label: weight'),
                  text: set.weight,
                  onChanged: (weight) => change(set.copyWith(weight: weight)),
                  check: set.readLoad,
                  isDecimal: set.unit == RampUnit.kilograms,
                  suffix: unit,
                )
              : Container(
                  constraints: const BoxConstraints(
                    minHeight: ValueCell.height,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(fieldRadius),
                  ),
                  child: unit,
                ),
        ),
        RemoveButton(
          label: label,
          onPressed: () => widget.onChanged(_sets.without(index)),
        ),
      ],
    );
  }
}
