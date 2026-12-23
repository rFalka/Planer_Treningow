import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_protocol.dart';
import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/protocol_notation.dart';
import '../../domain/recording/recording_setup.dart';
import '../formatting.dart';
import '../widgets/circle_button.dart';
import '../widgets/section_card.dart';
import '../widgets/segmented_pills.dart';

/// Skąd biorą się interwały: znalezione przez program, z wpisanego protokołu
/// albo żadne.
class SplitCard extends StatefulWidget {
  const SplitCard({super.key, required this.setup, required this.onChanged});

  final RecordingSetup setup;
  final ValueChanged<RecordingSetup> onChanged;

  @override
  State<SplitCard> createState() => _SplitCardState();
}

class _SplitCardState extends State<SplitCard> {
  late final _protocol = TextEditingController(
    text: widget.setup.protocol?.summary ?? '',
  );
  late SplitMethod _shown = _methodOf(widget.setup);
  String? _error;

  /// Kolejność przycisków u góry karty.
  static const _methods = [
    SplitMethod.found,
    SplitMethod.protocol,
    SplitMethod.whole,
  ];

  /// Poprawione ręcznie odcinki są w tym samym miejscu co znalezione.
  static SplitMethod _methodOf(RecordingSetup setup) =>
      setup.method == SplitMethod.custom ? SplitMethod.found : setup.method;

  @override
  void didUpdateWidget(SplitCard old) {
    super.didUpdateWidget(old);
    if (old.setup.method != widget.setup.method) {
      _shown = _methodOf(widget.setup);
    }
  }

  @override
  void dispose() {
    _protocol.dispose();
    super.dispose();
  }

  void _show(int index) {
    final method = _methods[index];
    setState(() {
      _shown = method;
      _error = null;
    });
    switch (method) {
      case SplitMethod.found:
        widget.onChanged(widget.setup.searching(by: widget.setup.searched));
      case SplitMethod.whole:
        widget.onChanged(widget.setup.withoutSplit());
      // Protokół trzeba najpierw wpisać; poprzedni dopasowuje się od razu.
      case SplitMethod.protocol when widget.setup.protocol != null:
        _fit();
      case SplitMethod.protocol || SplitMethod.custom:
    }
  }

  void _fit() {
    try {
      final parts = parseProtocolParts(_protocol.text, isMain: true);
      if (parts.isEmpty) {
        throw ValidationException(tr('Wpisz protokół.', 'Enter the protocol.'));
      }
      widget.onChanged(widget.setup.fittedTo(EnduranceProtocol(main: parts)));
      setState(() => _error = null);
      FocusScope.of(context).unfocus();
    } on AppException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => SectionCard(
    title: tr('Podział treningu', 'Workout split'),
    children: [
      SegmentedPills(
        labels: [
          tr('Wykryty', 'Detected'),
          tr('Protokół', 'Protocol'),
          tr('Bez podziału', 'None'),
        ],
        selected: _methods.indexOf(_shown),
        onSelected: _show,
      ),
      ...switch (_shown) {
        SplitMethod.protocol => _protocolFields(context),
        SplitMethod.whole => [
          _text(
            context,
            tr(
              'Cały zapis liczy się jako jeden ciągły wysiłek.',
              'The whole recording counts as one continuous effort.',
            ),
          ),
        ],
        SplitMethod.found || SplitMethod.custom => _foundFields(context),
      },
    ],
  );

  Widget _text(BuildContext context, String text) =>
      Text(text, style: Theme.of(context).textTheme.bodyMedium);

  List<Widget> _foundFields(BuildContext context) {
    final setup = widget.setup;
    final searchable = setup.searchable;
    return [
      _text(context, _describeFound(setup)),
      if (setup.method == SplitMethod.custom)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => widget.onChanged(setup.searching()),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(tr('Wykryj od nowa', 'Detect again')),
          ),
        )
      else if (searchable.length > 1)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text(tr('Wszystko razem', 'Everything')),
              selected: setup.searched == null,
              onSelected: (_) => widget.onChanged(setup.searching()),
            ),
            for (final channel in searchable)
              ChoiceChip(
                label: Text(channel.labelIn(setup.recording.activity)),
                selected: setup.searched == channel,
                onSelected: (_) =>
                    widget.onChanged(setup.searching(by: channel)),
              ),
          ],
        ),
    ];
  }

  static String _describeFound(RecordingSetup setup) {
    final work = setup.split.work;
    final count = countOf(
      work.length,
      tr('interwał', 'interval'),
      tr('interwały', 'intervals'),
      tr('interwałów', 'intervals'),
    );
    const fix = (
      polish:
          'Żeby coś poprawić, zaznacz fragment na wykresie i dodaj go albo '
          'usuń.',
      english:
          'To correct them, select a part of the chart and add or remove it.',
    );
    if (setup.method == SplitMethod.custom) {
      return tr('Poprawione ręcznie: $count.', 'Corrected by hand: $count.');
    }
    if (setup.split.hasIntervals) {
      return tr(
        'Znalezione: $count. ${fix.polish}',
        'Found: $count. ${fix.english}',
      );
    }
    if (work.singleOrNull case final effort?) {
      return tr(
        'Nie widać powtarzanych interwałów. Najmocniejszy ciągły wysiłek: '
            '${formatClock(effort.from)}–${formatClock(effort.to)}.',
        'No repeated intervals here. The hardest continuous effort: '
            '${formatClock(effort.from)}–${formatClock(effort.to)}.',
      );
    }
    return tr(
      'Nie widać powtarzanych interwałów, więc cały zapis liczy się jako '
          'jeden wysiłek. Możesz zaznaczyć fragment na wykresie i dodać go '
          'jako interwał albo wpisać protokół.',
      'No repeated intervals here, so the whole recording counts as one '
          'effort. You can select a part of the chart and add it as an '
          'interval, or enter a protocol.',
    );
  }

  List<Widget> _protocolFields(BuildContext context) {
    final theme = Theme.of(context);
    final setup = widget.setup;
    return [
      TextField(
        controller: _protocol,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _fit(),
        decoration: InputDecoration(
          labelText: tr('Część główna', 'Main part'),
          hintText: tr('4 × 4 min, przerwa 3 min', '4 × 4 min, 3 min recovery'),
          errorText: _error,
          errorMaxLines: 4,
        ),
      ),
      FilledButton.tonal(
        onPressed: _fit,
        child: Text(tr('Dopasuj do wykresu', 'Fit to the chart')),
      ),
      if (setup.fitted case final fitted?) ...[
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                tr(
                  'Pierwszy odcinek od '
                      '${formatClock(setup.split.work.first.from)}.',
                  'First interval from '
                      '${formatClock(setup.split.work.first.from)}.',
                ),
                style: theme.textTheme.bodyMedium,
              ),
            ),
            CircleButton(
              icon: Icons.remove_rounded,
              tooltip: tr('Przesuń o 5 s wcześniej', 'Move 5 s earlier'),
              background: theme.colorScheme.surfaceContainerHighest,
              onPressed: () => _shift(-5),
            ),
            CircleButton(
              icon: Icons.add_rounded,
              tooltip: tr('Przesuń o 5 s później', 'Move 5 s later'),
              background: theme.colorScheme.surfaceContainerHighest,
              onPressed: () => _shift(5),
            ),
          ],
        ),
        if (fitted.clarity < 0.4)
          _text(
            context,
            tr(
              'Ten protokół słabo pasuje do wykresu. Sprawdź czasy albo '
                  'przesuń go ręcznie.',
              'This protocol does not fit the chart well. Check the times or '
                  'move it by hand.',
            ),
          ),
      ],
    ];
  }

  void _shift(int seconds) =>
      widget.onChanged(widget.setup.shiftedBy(Duration(seconds: seconds)));
}
