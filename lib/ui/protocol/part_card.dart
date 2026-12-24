import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_protocol.dart';
import '../../domain/errors.dart';
import '../../domain/intensity.dart';
import '../../domain/language.dart';
import '../../domain/length_cell.dart';
import '../../domain/list_editing.dart';
import '../../domain/protocol_draft.dart';
import '../widgets/circle_button.dart';
import '../widgets/draggable_rows.dart';
import 'intensity_field.dart';
import 'length_field.dart';
import 'segment_rows.dart';
import 'value_cell.dart';

/// Element części głównej: nazwa układu i jego komórki.
///
/// Każdy układ ma inne wiersze, więc karta pokazuje tylko to, co w nim da się
/// ustawić.
class PartCard extends StatelessWidget {
  const PartCard({
    super.key,
    required this.part,
    required this.index,
    required this.onChanged,
    required this.onCopied,
    required this.onRemoved,
  });

  final PartDraft part;

  /// Miejsce na liście elementów.
  final int index;
  final ValueChanged<PartDraft> onChanged;
  final VoidCallback onCopied;
  final VoidCallback onRemoved;

  /// Błąd całego elementu. Błędy komórek stoją przy nich.
  String? _check() {
    try {
      part.read();
      return null;
    } on CellException {
      return null;
    } on ValidationException catch (error) {
      return error.message;
    }
  }

  /// Ile trwa element; `null`, dopóki czegoś w nim brakuje.
  String? get _length {
    try {
      return describeLength(part.read().steps(StepRole.work));
    } on ValidationException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _title(theme),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: switch (part) {
                  final IntervalDraft part => _intervals(part),
                  final SequenceDraft part => _sequence(theme, part),
                  final RestDraft part => [
                    _segment(
                      label: part.name,
                      segment: part.segment,
                      onChanged: (segment) =>
                          onChanged(part.withSegment(segment)),
                    ),
                  ],
                },
              ),
            ),
            FormField<void>(
              validator: (_) => _check(),
              builder: (field) => switch (field.errorText) {
                final error? => Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    error,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
                null => const SizedBox.shrink(),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _title(ThemeData theme) => Row(
    children: [
      const DragHandle(),
      Expanded(child: Text(part.name, style: theme.textTheme.titleMedium)),
      if (_length case final length?)
        Text(
          length,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      PopupMenuButton<VoidCallback>(
        tooltip: tr('Więcej: ${part.name}', 'More: ${part.name}'),
        icon: const Icon(Icons.more_horiz_rounded),
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: onCopied,
            child: Text(tr('Powiel', 'Duplicate')),
          ),
          PopupMenuItem(value: onRemoved, child: Text(tr('Usuń', 'Delete'))),
        ],
      ),
    ],
  );

  List<Widget> _intervals(IntervalDraft part) => [
    if (part.hasRounds)
      _count(
        tr('Serie', 'Sets'),
        part.rounds,
        (rounds) => onChanged(part.copyWith(rounds: rounds)),
      ),
    if (part.hasRepeats)
      _count(
        part.hasSteps
            ? tr('Powtórzenia', 'Repeats')
            : tr('Interwały', 'Intervals'),
        part.repeats,
        (repeats) => onChanged(part.copyWith(repeats: repeats)),
      ),
    if (part.hasSteps) ...[
      _PyramidSteps(part: part, onChanged: onChanged),
      _LabeledRow(
        label: tr('Intensywność', 'Intensity'),
        children: [
          IntensityField(
            label: part.name,
            intensity: part.intensity,
            onChanged: (intensity) =>
                onChanged(part.copyWith(intensity: intensity)),
            isOptional: false,
          ),
        ],
      ),
    ] else
      _LabeledRow(
        label: tr('Wysiłek', 'Work'),
        children: [
          LengthField(
            label: tr('Wysiłek: długość', 'Work: length'),
            cell: part.lengths.single,
            onChanged: (length) => onChanged(part.copyWith(lengths: [length])),
          ),
          IntensityField(
            label: tr('Wysiłek', 'Work'),
            intensity: part.intensity,
            onChanged: (intensity) =>
                onChanged(part.copyWith(intensity: intensity)),
            isOptional: false,
          ),
        ],
      ),
    if (part.hasRest)
      _rest(part.rest, (rest) => onChanged(part.copyWith(rest: rest))),
    if (part.hasRounds)
      _roundRest(
        part.roundRest,
        (rest) => onChanged(part.copyWith(roundRest: rest)),
      ),
  ];

  List<Widget> _sequence(ThemeData theme, SequenceDraft part) {
    void set(List<SegmentDraft> stages) =>
        onChanged(part.copyWith(stages: stages));
    return [
      SegmentRows(
        segments: part.stages,
        name: tr('Odcinek', 'Part'),
        hasOptionalIntensity: false,
        onChanged: set,
        onRemoved: set,
      ),
      _StageButtons(part: part, onChanged: onChanged),
      // Bieg narastający robi się raz, więc krotność tylko by przeszkadzała.
      if (part.layout != SequenceLayout.rising || part.isRepeated) ...[
        _count(
          tr('Powtórzenia', 'Repeats'),
          part.repeats,
          (repeats) => onChanged(part.copyWith(repeats: repeats)),
        ),
        if (part.isRepeated) ...[
          _rest(part.rest, (rest) => onChanged(part.copyWith(rest: rest))),
          _count(
            tr('Serie', 'Sets'),
            part.rounds,
            (rounds) => onChanged(part.copyWith(rounds: rounds)),
          ),
        ],
        if (part.hasRoundRest)
          _roundRest(
            part.roundRest,
            (rest) => onChanged(part.copyWith(roundRest: rest)),
          ),
      ],
    ];
  }

  Widget _count(String label, String text, ValueChanged<String> onChanged) =>
      _LabeledRow(
        label: label,
        children: [
          ValueCell(
            label: label,
            text: text,
            onChanged: onChanged,
            check: PartDraft.checkCount,
          ),
          _Steppers(label: label, text: text, onChanged: onChanged),
        ],
      );

  Widget _rest(SegmentDraft rest, ValueChanged<SegmentDraft> onChanged) =>
      _segment(
        label: tr('Przerwa', 'Recovery'),
        segment: rest,
        onChanged: onChanged,
        emptyHint: tr('brak', 'none'),
      );

  /// Pusta znaczy, że między seriami jest taka sama przerwa jak w serii.
  Widget _roundRest(SegmentDraft rest, ValueChanged<SegmentDraft> onChanged) =>
      _segment(
        label: tr('Między seriami', 'Between sets'),
        segment: rest,
        onChanged: onChanged,
        emptyHint: tr('ta sama', 'same'),
      );

  /// Przerwa w dwóch komórkach. Z [emptyHint] jej długości można nie podać.
  Widget _segment({
    required String label,
    required SegmentDraft segment,
    required ValueChanged<SegmentDraft> onChanged,
    String? emptyHint,
  }) => _LabeledRow(
    label: label,
    children: [
      LengthField(
        label: tr('$label: długość', '$label: length'),
        cell: segment.length,
        onChanged: (length) => onChanged(segment.withLength(length)),
        isOptional: emptyHint != null,
        hint: emptyHint,
      ),
      IntensityField(
        label: label,
        intensity: segment.intensity,
        onChanged: (intensity) => onChanged(segment.withIntensity(intensity)),
      ),
    ],
  );
}

/// Podpis i komórki w jednym wierszu, a gdy jest na to za wąsko, podpis nad
/// nimi.
class _LabeledRow extends StatelessWidget {
  const _LabeledRow({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  static const _labelWidth = 104.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = Text(
      label,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    final cells = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [for (final child in children) Expanded(child: child)],
    );
    return LayoutBuilder(
      builder: (context, constraints) =>
          isNarrowRow(context, constraints.maxWidth)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [text, cells],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _labelWidth,
                  height: ValueCell.height,
                  child: Align(alignment: Alignment.centerLeft, child: text),
                ),
                Expanded(child: cells),
              ],
            ),
    );
  }
}

/// Przyciski − i + obok liczby powtórzeń.
class _Steppers extends StatelessWidget {
  const _Steppers({
    required this.label,
    required this.text,
    required this.onChanged,
  });

  final String label;
  final String text;
  final ValueChanged<String> onChanged;

  void _change(int by) {
    final count = (int.tryParse(text) ?? 0) + by;
    onChanged('${count.clamp(1, ProtocolPart.maxIntervals)}');
  }

  @override
  Widget build(BuildContext context) {
    final background = Theme.of(context).colorScheme.surfaceContainerHighest;
    return SizedBox(
      height: ValueCell.height,
      child: Row(
        spacing: 8,
        children: [
          for (final (by, icon, tooltip) in [
            (-1, Icons.remove_rounded, tr('$label: mniej', '$label: less')),
            (1, Icons.add_rounded, tr('$label: więcej', '$label: more')),
          ])
            CircleButton(
              icon: icon,
              tooltip: tooltip,
              background: background,
              onPressed: () => _change(by),
            ),
        ],
      ),
    );
  }
}

/// Stopnie piramidy: komórka na każdy, wspólna jednostka i przyciski, które
/// dodają albo zabierają ostatni.
class _PyramidSteps extends StatelessWidget {
  const _PyramidSteps({required this.part, required this.onChanged});

  final IntervalDraft part;
  final ValueChanged<PartDraft> onChanged;

  static const _cellWidth = 58.0;

  void _set(List<LengthCell> lengths) =>
      onChanged(part.copyWith(lengths: lengths));

  @override
  Widget build(BuildContext context) {
    final background = Theme.of(context).colorScheme.surfaceContainerHighest;
    final lengths = part.lengths;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (index, length) in lengths.indexed)
          SizedBox(
            width: _cellWidth,
            child: LengthField(
              label: tr('Stopień ${index + 1}', 'Step ${index + 1}'),
              cell: length,
              hasUnit: false,
              isFollowed: index < lengths.length - 1,
              onChanged: (length) => _set(lengths.withReplaced(index, length)),
            ),
          ),
        UnitButton(
          unit: part.unit,
          onSelected: (unit) => onChanged(part.withUnit(unit)),
        ),
        if (lengths.length > 2)
          CircleButton(
            icon: Icons.remove_rounded,
            tooltip: tr('Usuń ostatni stopień', 'Remove the last step'),
            size: 40,
            background: background,
            onPressed: () => _set(lengths.without(lengths.length - 1)),
          ),
        CircleButton(
          icon: Icons.add_rounded,
          tooltip: tr('Dodaj stopień', 'Add a step'),
          size: 40,
          background: background,
          onPressed: () => _set(lengths.withAdded(lengths.last)),
        ),
      ],
    );
  }
}

/// Dodawanie wierszy do układu o różnej intensywności.
class _StageButtons extends StatelessWidget {
  const _StageButtons({required this.part, required this.onChanged});

  final SequenceDraft part;
  final ValueChanged<PartDraft> onChanged;

  /// Nowy wiersz z liczbami ostatniego takiego samego, bo zwykle zmienia się
  /// w nim tylko jedna.
  void _add({required bool isRest}) {
    final last = part.stages
        .where((stage) => stage.isRest == isRest)
        .lastOrNull;
    onChanged(
      part.copyWith(
        stages: part.stages.withAdded(
          SegmentDraft(
            length: last?.length ?? const LengthCell.empty(),
            intensity:
                last?.intensity ?? (isRest ? null : const TargetIntensity()),
            isRest: isRest,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    children: [
      TextButton.icon(
        onPressed: () => _add(isRest: false),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('Odcinek', 'Part')),
      ),
      if (part.layout == SequenceLayout.varied)
        TextButton.icon(
          onPressed: () => _add(isRest: true),
          icon: const Icon(Icons.add_rounded),
          label: Text(tr('Przerwa', 'Recovery')),
        ),
    ],
  );
}
