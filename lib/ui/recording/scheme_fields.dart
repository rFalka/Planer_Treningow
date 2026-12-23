import 'package:material_ui/material_ui.dart';

import '../../data/plan_repository.dart';
import '../../domain/endurance_protocol.dart';
import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/protocol_notation.dart';
import '../../domain/recording/effort_signal.dart';
import '../../domain/recording/protocol_fitting.dart';
import '../../domain/recording/recording_setup.dart';
import '../../domain/recording/workout_scheme.dart';
import '../editor/plan_field.dart';
import '../formatting.dart';
import '../settings_controller.dart';
import '../widgets/note_dialog.dart';
import '../widgets/placement_row.dart';
import '../widgets/tile_description.dart';
import 'scheme_sheet.dart';

/// Schemat narzucony z góry: co w zapisie jest rozgrzewką, wysiłkiem, przerwą
/// i rozchodzeniem. Można go wybrać z gotowych albo wpisać.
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
  final _form = GlobalKey<FormState>();
  final _warmUp = TextEditingController();
  final _main = TextEditingController();
  final _coolDown = TextEditingController();
  String? _error;

  /// Podpowiedź przy zapisywaniu, np. nazwa wybranego schematu.
  String _name = '';

  @override
  void initState() {
    super.initState();
    if (widget.setup.protocol case final protocol?) _write(protocol);
  }

  @override
  void dispose() {
    _warmUp.dispose();
    _main.dispose();
    _coolDown.dispose();
    super.dispose();
  }

  void _write(EnduranceProtocol protocol) {
    _warmUp.text = formatParts(protocol.warmUp);
    _main.text = protocol.summary;
    _coolDown.text = formatParts(protocol.coolDown);
  }

  static void _checkMain(String text) {
    if (parseProtocolParts(text, isMain: true).isEmpty) {
      throw ValidationException(
        tr('Wpisz część główną.', 'Enter the main part.'),
      );
    }
  }

  /// Schemat z pól; `null`, gdy któreś ma błąd, który widać przy polu.
  EnduranceProtocol? _read() => _form.currentState!.validate()
      ? parseProtocol(
          _main.text,
          warmUp: _warmUp.text,
          coolDown: _coolDown.text,
        )
      : null;

  void _place({bool? followsChart}) {
    final protocol = _read();
    if (protocol == null) return;
    try {
      widget.onChanged(
        widget.setup.placing(protocol, followsChart: followsChart),
      );
      setState(() => _error = null);
      FocusScope.of(context).unfocus();
    } on AppException catch (error) {
      setState(() => _error = error.message);
    }
  }

  Future<void> _choose() async {
    final scheme = await chooseScheme(context, plans: widget.plans);
    if (scheme == null || !mounted) return;
    _name = scheme.name;
    _write(scheme.protocol);
    _place();
  }

  Future<void> _save() async {
    final protocol = _read();
    if (protocol == null) return;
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
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        FilledButton.tonalIcon(
          onPressed: _choose,
          icon: const Icon(Icons.format_list_bulleted_rounded),
          label: Text(tr('Wybierz schemat', 'Choose a scheme')),
        ),
        _fields(Theme.of(context)),
        if (_error case final error?)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton(
              onPressed: _place,
              child: Text(tr('Dopasuj do wykresu', 'Fit to the chart')),
            ),
            TextButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.bookmark_add_outlined),
              label: Text(tr('Zapisz schemat', 'Save the scheme')),
            ),
          ],
        ),
        if (widget.setup.placed case final placed?)
          ..._placement(widget.setup, placed),
      ],
    ),
  );

  Widget _fields(ThemeData theme) => Theme(
    // Zwykłe tło pola jest takie samo jak karty, na której leży.
    data: theme.copyWith(
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        fillColor: theme.colorScheme.surfaceContainerHighest,
      ),
    ),
    child: Column(
      spacing: 10,
      children: [
        PlanField(
          controller: _warmUp,
          label: tr('Rozgrzewka (opcjonalnie)', 'Warm-up (optional)'),
          hint: tr('np. 6 min', 'e.g. 6 min'),
          check: parseProtocolParts,
        ),
        PlanField(
          controller: _main,
          label: tr('Część główna', 'Main part'),
          hint: tr(
            'np. 4 × 4 min, przerwa 3 min',
            'e.g. 4 × 4 min, 3 min recovery',
          ),
          check: _checkMain,
        ),
        PlanField(
          controller: _coolDown,
          label: tr('Rozchodzenie (opcjonalnie)', 'Cooldown (optional)'),
          hint: tr('np. 9 min', 'e.g. 9 min'),
          check: parseProtocolParts,
        ),
      ],
    ),
  );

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
          onChanged: (value) => _place(followsChart: value),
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
