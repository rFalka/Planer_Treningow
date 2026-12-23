import 'package:material_ui/material_ui.dart';

import '../../data/plan_repository.dart';
import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/recording/recording_setup.dart';
import '../formatting.dart';
import '../widgets/section_card.dart';
import '../widgets/segmented_pills.dart';
import 'scheme_fields.dart';

/// Skąd biorą się interwały: znalezione przez program, ze schematu narzuconego
/// z góry albo żadne.
class SplitCard extends StatefulWidget {
  const SplitCard({
    super.key,
    required this.setup,
    required this.plans,
    required this.onChanged,
  });

  final RecordingSetup setup;

  /// Plany, z których da się wziąć schemat.
  final PlanRepository plans;
  final ValueChanged<RecordingSetup> onChanged;

  @override
  State<SplitCard> createState() => _SplitCardState();
}

class _SplitCardState extends State<SplitCard> {
  late SplitMethod _shown = _methodOf(widget.setup);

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

  void _show(int index) {
    final method = _methods[index];
    setState(() => _shown = method);
    final setup = widget.setup;
    switch (method) {
      case SplitMethod.found:
        widget.onChanged(setup.searching(by: setup.searched));
      case SplitMethod.whole:
        widget.onChanged(setup.withoutSplit());
      // Schemat trzeba najpierw podać; poprzedni kładzie się od razu.
      case SplitMethod.protocol when setup.protocol != null:
        try {
          widget.onChanged(setup.placing(setup.protocol!));
        } on AppException {
          // Po przycięciu mógł się przestać mieścić; pola go pokażą.
        }
      case SplitMethod.protocol || SplitMethod.custom:
    }
  }

  @override
  Widget build(BuildContext context) => SectionCard(
    title: tr('Podział treningu', 'Workout split'),
    children: [
      SegmentedPills(
        labels: [
          tr('Wykryty', 'Detected'),
          tr('Schemat', 'Scheme'),
          tr('Bez podziału', 'None'),
        ],
        selected: _methods.indexOf(_shown),
        onSelected: _show,
      ),
      ...switch (_shown) {
        SplitMethod.protocol => [
          SchemeFields(
            setup: widget.setup,
            plans: widget.plans,
            onChanged: widget.onChanged,
          ),
        ],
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
          'jako interwał albo narzucić schemat.',
      'No repeated intervals here, so the whole recording counts as one '
          'effort. You can select a part of the chart and add it as an '
          'interval, or impose a scheme.',
    );
  }
}
