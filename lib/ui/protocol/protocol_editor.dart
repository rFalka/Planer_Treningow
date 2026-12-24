import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_protocol.dart';
import '../../domain/errors.dart';
import '../../domain/intensity.dart';
import '../../domain/language.dart';
import '../../domain/list_editing.dart';
import '../../domain/plan_block.dart';
import '../../domain/protocol_draft.dart';
import '../theme.dart';
import '../widgets/draggable_rows.dart';
import '../widgets/protocol_overview.dart';
import 'part_card.dart';
import 'segment_rows.dart';
import 'template_sheet.dart';
import 'week_strip.dart';

/// Protokół z komórek: rozgrzewka, część główna i rozchodzenie.
///
/// Wspólny dla kreatora planu i schematu w analizie pliku. Sam niczego nie
/// zapisuje: pokazuje [draft] i oddaje zmieniony przez [onChanged]. Komórki
/// sprawdza formularz, w którym leży.
class ProtocolEditor extends StatefulWidget {
  const ProtocolEditor({
    super.key,
    required this.draft,
    required this.onChanged,
    this.weeks,
    this.week = 1,
    this.onWeekSelected,
  });

  final ProtocolDraft draft;
  final ValueChanged<ProtocolDraft> onChanged;

  /// Tygodnie bloku; `null`, gdy część główna jest zawsze taka sama.
  final BlockWeeks? weeks;

  /// Tydzień bloku widoczny w komórkach części głównej, od 1.
  final int week;
  final ValueChanged<int>? onWeekSelected;

  @override
  State<ProtocolEditor> createState() => _ProtocolEditorState();
}

class _ProtocolEditorState extends State<ProtocolEditor> {
  /// Dopiero co dodany wiersz, w którym od razu się pisze.
  Object? _added;

  /// Przycisk pod elementami części głównej.
  final _addPartKey = GlobalKey();

  ProtocolDraft get _draft => widget.draft;
  List<PartDraft> get _parts => _draft.main.inWeek(widget.week);

  /// Cofnięcie usunięcia po kolejnej zmianie zgubiłoby ją, więc komunikat
  /// znika.
  void _change(ProtocolDraft draft) {
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    widget.onChanged(draft);
  }

  void _changeWithUndo(ProtocolDraft draft) {
    final before = _draft;
    _change(draft);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(tr('Usunięto element', 'Element removed')),
        duration: const Duration(seconds: 6),
        persist: false,
        action: SnackBarAction(
          label: tr('Cofnij', 'Undo'),
          onPressed: () => widget.onChanged(before),
        ),
      ),
    );
  }

  ProtocolDraft _withParts(List<PartDraft> parts) =>
      _draft.copyWith(main: _draft.main.withWeek(widget.week, parts));

  Future<void> _addPart() async {
    final template = await chooseTemplate(context);
    if (template == null || !mounted) return;
    _change(
      _withParts([
        ..._parts,
        for (final part in template.parts) PartDraft.of(part),
      ]),
    );
    // Nowy element ma być widać w całości, razem z przyciskiem na następny.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final button = _addPartKey.currentContext;
      if (button == null) return;
      Scrollable.ensureVisible(
        button,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 22,
    children: [
      _segments(
        title: StepRole.warmUp.label,
        add: tr('Dodaj element rozgrzewki', 'Add a warm-up element'),
        segments: _draft.warmUp,
        first: ZoneIntensity(2),
        update: (segments) => _draft.copyWith(warmUp: segments),
      ),
      _main(),
      _segments(
        title: StepRole.coolDown.label,
        add: tr('Dodaj element rozchodzenia', 'Add a cooldown element'),
        segments: _draft.coolDown,
        first: ZoneIntensity(1),
        update: (segments) => _draft.copyWith(coolDown: segments),
      ),
      ?_preview(),
    ],
  );

  /// Rozgrzewka albo rozchodzenie: odcinki w wierszach. Nowy ma
  /// intensywność poprzedniego, a pierwszy [first].
  Widget _segments({
    required String title,
    required String add,
    required List<SegmentDraft> segments,
    required Intensity first,
    required ProtocolDraft Function(List<SegmentDraft> segments) update,
  }) => _section(
    title: title,
    children: [
      if (segments.isNotEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
            child: SegmentRows(
              segments: segments,
              name: title,
              added: _added,
              onChanged: (segments) => _change(update(segments)),
              onRemoved: (segments) => _changeWithUndo(update(segments)),
            ),
          ),
        ),
      _addButton(add, () {
        final segment = SegmentDraft(
          intensity: segments.isEmpty ? first : segments.last.intensity,
        );
        _added = segment.id;
        // Tylko raz: przestawiony wiersz powstaje na nowo i znów otworzyłby
        // klawiaturę.
        WidgetsBinding.instance.addPostFrameCallback((_) => _added = null);
        _change(update(segments.withAdded(segment)));
      }),
    ],
  );

  Widget _main() {
    final parts = _parts;
    final weeks = widget.weeks;
    return _section(
      title: tr('Część główna', 'Main part'),
      children: [
        // Bez części głównej nie ma jeszcze czego zmieniać.
        if (weeks != null &&
            weeks.count > 1 &&
            _draft.main.inWeek(1).isNotEmpty)
          WeekStrip(
            weeks: weeks,
            main: _draft.main,
            selected: widget.week,
            onSelected: (week) => widget.onWeekSelected?.call(week),
            onReset: () => _change(
              _draft.copyWith(main: _draft.main.withoutWeek(widget.week)),
            ),
          ),
        if (parts.isNotEmpty)
          DraggableRows(
            items: parts,
            idOf: (part) => part.id,
            spacing: 10,
            radius: cardRadius,
            onChanged: (parts) => _change(_withParts(parts)),
            itemBuilder: (context, index) => PartCard(
              part: parts[index],
              index: index,
              onChanged: (part) =>
                  _change(_withParts(parts.withReplaced(index, part))),
              onCopied: () => _change(
                _withParts(parts.withInserted(index + 1, parts[index].copy())),
              ),
              onRemoved: () =>
                  _changeWithUndo(_withParts(parts.without(index))),
            ),
          ),
        FormField<void>(
          validator: (_) => _parts.every((part) => part is RestDraft)
              ? tr(
                  'Dodaj co najmniej jeden wysiłek.',
                  'Add at least one effort.',
                )
              : null,
          builder: (field) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              if (field.errorText case final error?)
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              KeyedSubtree(
                key: _addPartKey,
                child: _addButton(
                  tr('Dodaj element części głównej', 'Add a main part element'),
                  _addPart,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _section({required String title, required List<Widget> children}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          ...children,
        ],
      );

  Widget _addButton(String label, VoidCallback onPressed) =>
      FilledButton.tonalIcon(
        onPressed: onPressed,
        icon: const Icon(Icons.add_rounded),
        label: Text(label),
      );

  /// Cały trening jako pasek; `null`, dopóki którejś komórki brakuje.
  Widget? _preview() {
    final EnduranceProtocol protocol;
    try {
      protocol = _draft.read(week: widget.week);
    } on ValidationException {
      return null;
    }
    final weeks = widget.weeks;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              weeks == null || weeks.count == 1
                  ? tr('Razem ${protocol.total}', '${protocol.total} in total')
                  : tr(
                      'Tydzień ${weeks.first + widget.week - 1}: razem '
                          '${protocol.total}',
                      'Week ${weeks.first + widget.week - 1}: '
                          '${protocol.total} in total',
                    ),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            ProtocolStrip(steps: protocol.steps),
          ],
        ),
      ),
    );
  }
}
