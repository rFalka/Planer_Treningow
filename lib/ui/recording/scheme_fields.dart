import 'package:material_ui/material_ui.dart';

import '../../data/plan_repository.dart';
import '../../domain/endurance_protocol.dart';
import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/recording/effort_signal.dart';
import '../../domain/recording/protocol_fitting.dart';
import '../../domain/recording/recording_setup.dart';
import '../../domain/recording/workout_scheme.dart';
import '../formatting.dart';
import '../protocol/scheme_screen.dart';
import '../settings_controller.dart';
import '../widgets/note_dialog.dart';
import '../widgets/placement_row.dart';
import '../widgets/protocol_overview.dart';
import '../widgets/tile_description.dart';
import 'scheme_sheet.dart';

/// Schemat narzucony z góry: co w zapisie jest rozgrzewką, wysiłkiem, przerwą
/// i rozchodzeniem. Można go wybrać z gotowych albo ułożyć z komórek.
class SchemeFields extends StatefulWidget {
  const SchemeFields({
    super.key,
    required this.setup,
    required this.plans,
    required this.onChanged,
  });

  final RecordingSetup setup;

  /// Plany, z których da się wziąć protokół.
  final PlanRepository plans;
  final ValueChanged<RecordingSetup> onChanged;

  @override
  State<SchemeFields> createState() => _SchemeFieldsState();
}

class _SchemeFieldsState extends State<SchemeFields> {
  String? _error;

  /// Schemat, którego nie udało się położyć na zapisie. Zostaje do poprawki.
  EnduranceProtocol? _rejected;

  /// Podpowiedź przy zapisywaniu, np. nazwa wybranego schematu.
  String _name = '';

  EnduranceProtocol? get _protocol => _rejected ?? widget.setup.protocol;

  void _place(EnduranceProtocol protocol, {bool? followsChart}) {
    try {
      widget.onChanged(
        widget.setup.placing(protocol, followsChart: followsChart),
      );
      setState(() {
        _error = null;
        _rejected = null;
      });
    } on AppException catch (error) {
      setState(() {
        _error = error.message;
        _rejected = protocol;
      });
    }
  }

  Future<void> _choose() async {
    final scheme = await chooseScheme(context, plans: widget.plans);
    if (scheme == null || !mounted) return;
    _name = scheme.name;
    _place(scheme.protocol);
  }

  Future<void> _edit() async {
    final protocol = await SchemeScreen.open(context, initial: _protocol);
    if (protocol != null && mounted) _place(protocol);
  }

  Future<void> _save(EnduranceProtocol protocol) async {
    final settings = SettingsScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = await showSchemeNameDialog(context, initial: _name);
    if (name == null || name.isEmpty) return;
    _name = name;
    try {
      await settings.change(
        settings.current.withScheme(WorkoutScheme(name, protocol)),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Schemat „$name” jest na liście do wyboru.',
              'The scheme “$name” is on the list to choose from.',
            ),
          ),
        ),
      );
    } on AppException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final protocol = _protocol;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        FilledButton.tonalIcon(
          onPressed: _choose,
          icon: const Icon(Icons.format_list_bulleted_rounded),
          label: Text(tr('Wybierz schemat', 'Choose a scheme')),
        ),
        if (protocol == null)
          TextButton.icon(
            onPressed: _edit,
            icon: const Icon(Icons.add_rounded),
            label: Text(tr('Ułóż własny', 'Build your own')),
          )
        else ...[
          Text(keepUnits(protocol.outline), style: theme.textTheme.bodyLarge),
          ProtocolStrip(steps: protocol.steps),
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: _edit,
                icon: const Icon(Icons.edit_outlined),
                label: Text(tr('Zmień', 'Change')),
              ),
              TextButton.icon(
                onPressed: () => _save(protocol),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: Text(tr('Zapisz schemat', 'Save the scheme')),
              ),
            ],
          ),
        ],
        if (_error case final error?)
          Text(error, style: TextStyle(color: theme.colorScheme.error))
        else if (widget.setup.placed case final placed?)
          ..._placement(widget.setup, placed),
      ],
    );
  }

  List<Widget> _placement(RecordingSetup setup, PlacedProtocol placed) {
    final work = setup.split.work;
    final planned = setup.protocol!.intervals;
    final theme = Theme.of(context);
    return [
      if (work.isNotEmpty)
        PlacementRow(
          text: planned == 1
              ? tr(
                  'Wysiłek od ${formatClock(work.first.from)} '
                      'do ${formatClock(work.first.to)}.',
                  'Work from ${formatClock(work.first.from)} '
                      'to ${formatClock(work.first.to)}.',
                )
              : tr(
                  'Interwały: ${work.length} z $planned, pierwszy od '
                      '${formatClock(work.first.from)}.',
                  'Intervals: ${work.length} of $planned, the first from '
                      '${formatClock(work.first.from)}.',
                ),
          onShifted: (change) => widget.onChanged(setup.shiftedBy(change)),
        ),
      // Z samego tętna i tak nie widać, kiedy dokładnie zmienił się wysiłek.
      if (EffortSignal.outputOf(setup.recording) != null)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            tr('Granice według wykresu', 'Boundaries from the chart'),
          ),
          subtitle: TileDescription(
            tr(
              'Odcinki zaczynają się tam, gdzie naprawdę zmieniła się praca. '
                  'Wyłącz, żeby trwały co do sekundy tyle, ile w schemacie.',
              'Intervals start where the work really changed. Turn off to '
                  'keep them exactly as long as in the scheme.',
            ),
          ),
          value: setup.followsChart,
          onChanged: (value) => _place(setup.protocol!, followsChart: value),
        ),
      if (!placed.isClear)
        Text(
          tr(
            'Ten schemat słabo pasuje do wykresu. Sprawdź czasy albo przesuń '
                'go ręcznie.',
            'This scheme does not fit the chart well. Check the times or move '
                'it by hand.',
          ),
          style: theme.textTheme.bodyMedium,
        ),
    ];
  }
}
