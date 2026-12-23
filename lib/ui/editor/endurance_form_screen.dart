import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_equipment.dart';
import '../../domain/endurance_protocol.dart';
import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/exercise_library.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/plan_block.dart';
import '../../domain/plan_notation.dart';
import '../../domain/protocol_notation.dart';
import '../../domain/protocol_table.dart';
import '../../domain/weekly_intervals.dart';
import '../theme.dart';
import '../widgets/grouped_card.dart';
import '../widgets/number_field.dart';
import '../widgets/tile_description.dart';
import 'clean_text_formatter.dart';
import 'form_bar.dart';
import 'plan_field.dart';

/// Dodawanie lub zmiana treningu wytrzymałościowego.
///
/// Protokół wpisuje się w takim zapisie, jaki stoi w planach PDF, albo wkleja
/// w całości z tabeli. Podgląd pod spodem pokazuje, jak aplikacja go
/// zrozumiała.
class EnduranceFormScreen extends StatefulWidget {
  const EnduranceFormScreen({
    super.key,
    required this.library,
    this.initial,
    this.weeks,
  });

  final ExerciseLibrary library;

  /// Zmieniane ćwiczenie; `null` przy dodawaniu nowego.
  final EnduranceExercise? initial;

  /// Tygodnie bloku, w którym jest ćwiczenie; `null`, gdy plan nie ma
  /// tygodni.
  final BlockWeeks? weeks;

  static Future<EnduranceExercise?> open(
    BuildContext context, {
    required ExerciseLibrary library,
    EnduranceExercise? initial,
    BlockWeeks? weeks,
  }) => Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) =>
          EnduranceFormScreen(library: library, initial: initial, weeks: weeks),
    ),
  );

  @override
  State<EnduranceFormScreen> createState() => _EnduranceFormScreenState();
}

class _EnduranceFormScreenState extends State<EnduranceFormScreen> {
  final _form = GlobalKey<FormState>();
  final _nameKey = GlobalKey<FormFieldState<String>>();
  final _nameFocus = FocusNode();
  final _name = TextEditingController();
  final _equipmentName = TextEditingController();
  final _incline = TextEditingController();
  final _warmUp = TextEditingController();
  final _main = TextEditingController();
  final _coolDown = TextEditingController();
  final _notes = TextEditingController();
  EnduranceEquipment _equipment = EnduranceEquipment.treadmill;
  String? _error;
  late final String _untouched;

  List<TextEditingController> get _controllers => [
    _name,
    _equipmentName,
    _incline,
    _warmUp,
    _main,
    _coolDown,
    _notes,
  ];

  bool get _isNew => widget.initial == null;

  @override
  void initState() {
    super.initState();
    if (widget.initial case final exercise?) _fill(exercise);
    _untouched = _snapshot();
    for (final controller in [_warmUp, _main, _coolDown]) {
      controller.addListener(_refreshPreview);
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    _nameFocus.dispose();
    super.dispose();
  }

  void _refreshPreview() => setState(() {});

  String _snapshot() => [
    for (final controller in _controllers) controller.text,
    _equipment,
  ].join('\u0000');

  void _fill(EnduranceExercise exercise) {
    _name.text = exercise.name;
    _equipment = exercise.equipment;
    _equipmentName.text = exercise.equipmentName;
    _incline.text = switch (exercise.incline) {
      final incline? => formatNumber(incline),
      null => '',
    };
    _warmUp.text = formatParts(exercise.protocol.warmUp);
    _main.text = WeeklyIntervals.format(
      exercise.protocol.main,
      exercise.changes,
      weeks: widget.weeks,
    );
    _coolDown.text = formatParts(exercise.protocol.coolDown);
    _notes.text = exercise.notes.map((note) => '- $note').join('\n');
  }

  /// Rozdziela wklejoną tabelę z planu na pola. Puste pola tabeli nie kasują
  /// tego, co już wpisano.
  Future<void> _paste() async {
    final table = await showDialog<ProtocolTable>(
      context: context,
      builder: (_) => const _PasteDialog(),
    );
    if (table == null) return;
    setState(() {
      if (table.equipment case final equipment?) _equipment = equipment;
      if (table.incline case final incline?) {
        _incline.text = formatNumber(incline);
      }
      if (table.name.isNotEmpty) _name.text = table.name;
      if (table.warmUp.isNotEmpty) _warmUp.text = _tidy(table.warmUp);
      _main.text = _tidyMain(table.main);
      if (table.coolDown.isNotEmpty) _coolDown.text = _tidy(table.coolDown);
      if (table.notes.isNotEmpty) {
        _notes.text = table.notes.map((note) => '- $note').join('\n');
      }
    });
  }

  /// Zapis aplikacji zamiast surowego tekstu z PDF; gdy tekstu nie da się
  /// odczytać, zostaje taki, jaki był, a pole pokaże błąd.
  static String _tidy(String text) {
    try {
      return formatParts(parseProtocolParts(text));
    } on ValidationException {
      return text;
    }
  }

  String _tidyMain(String text) {
    try {
      final weekly = WeeklyIntervals.parse(text, weeks: widget.weeks);
      // Tygodnie spoza bloku mają zostać widoczne, żeby podgląd o nich
      // powiedział.
      if (weekly.skippedWeeks.isNotEmpty) return text;
      return WeeklyIntervals.format(
        weekly.first,
        weekly.changes,
        weeks: widget.weeks,
      );
    } on ValidationException {
      return text;
    }
  }

  WeeklyIntervals _readMain(String text) =>
      WeeklyIntervals.parse(text, weeks: widget.weeks);

  static double? _readIncline(String text) => text.trim().isEmpty
      ? null
      : parseNumber(text.replaceAll('%', '')) ??
            (throw ValidationException(
              tr('Nachylenie: wpisz liczbę.', 'Incline: enter a number.'),
            ));

  EnduranceExercise _build() {
    final weekly = _readMain(_main.text);
    return EnduranceExercise(
      name: _name.text.trim(),
      equipment: _equipment,
      equipmentName: _equipment == EnduranceEquipment.other
          ? _equipmentName.text.trim()
          : '',
      incline: _equipment.hasIncline ? _readIncline(_incline.text) : null,
      protocol: EnduranceProtocol(
        warmUp: parseProtocolParts(_warmUp.text),
        main: weekly.first,
        coolDown: parseProtocolParts(_coolDown.text),
      ),
      notes: parseNotes(_notes.text),
      changes: weekly.changes,
    );
  }

  void _save() {
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(invalid.first.context, alignment: 0.1);
      return;
    }
    try {
      Navigator.of(context).pop(_build());
    } on AppException catch (error) {
      setState(() => _error = error.message);
    }
  }

  Future<void> _leave() async {
    if (_snapshot() != _untouched && !await confirmDiscard(context)) return;
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: FormBar(
          title: tr('Wytrzymałość', 'Endurance'),
          onClose: _leave,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _paste,
                  icon: const Icon(Icons.content_paste_rounded),
                  label: Text(
                    tr('Wklej protokół z PDF', 'Paste a protocol from PDF'),
                  ),
                ),
                ExerciseNameField(
                  controller: _name,
                  focusNode: _nameFocus,
                  fieldKey: _nameKey,
                  library: _isNew ? widget.library : null,
                  onSelected: (exercise) => setState(() {
                    if (exercise is EnduranceExercise) _fill(exercise);
                  }),
                ),
                _equipmentChoice(theme),
                if (_equipment == EnduranceEquipment.other)
                  PlanField(
                    controller: _equipmentName,
                    label: tr('Nazwa sprzętu', 'Equipment name'),
                    hint: tr('np. Orbitrek', 'e.g. Elliptical'),
                    check: _checkEquipmentName,
                  ),
                if (_equipment.hasIncline)
                  PlanField(
                    controller: _incline,
                    label: tr(
                      'Nachylenie w % (opcjonalnie)',
                      'Incline in % (optional)',
                    ),
                    hint: tr('np. 18', 'e.g. 18'),
                    check: _readIncline,
                    number: true,
                  ),
                PlanField(
                  controller: _warmUp,
                  label: tr('Rozgrzewka (opcjonalnie)', 'Warm-up (optional)'),
                  hint: tr(
                    'np. 6 min Z2 → 2 min Z4 → 2 min Z2',
                    'e.g. 6 min Z2 → 2 min Z4 → 2 min Z2',
                  ),
                  helper: tr(
                    'Odcinki rozdziel strzałką (->), plusem albo nowym '
                        'wierszem',
                    'Separate intervals with an arrow (->), a plus or a new '
                        'line',
                  ),
                  check: parseProtocolParts,
                  lines: 2,
                ),
                PlanField(
                  controller: _main,
                  label: tr('Część główna', 'Main part'),
                  hint: tr(
                    'np. 6 x 2 min, przerwa 2 min Z1',
                    'e.g. 6 x 2 min, 2 min Z1 recovery',
                  ),
                  helper: _mainHelper,
                  check: _readMain,
                  lines: 3,
                ),
                PlanField(
                  controller: _coolDown,
                  label: tr(
                    'Rozchodzenie (opcjonalnie)',
                    'Cooldown (optional)',
                  ),
                  hint: tr('np. 8 min Z1', 'e.g. 8 min Z1'),
                  check: parseProtocolParts,
                ),
                ?_preview(theme),
                PlanField(
                  controller: _notes,
                  label: tr('Wskazówki (opcjonalnie)', 'Cues (optional)'),
                  helper: tr(
                    'Widać je w trakcie odliczania. Każda od myślnika.',
                    'Shown during the countdown. Start each with a dash.',
                  ),
                  lines: 4,
                ),
                _NotationHelp(hasWeeks: widget.weeks != null),
                if (_error case final error?)
                  Text(error, style: TextStyle(color: theme.colorScheme.error)),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(
            screenPadding,
            8,
            screenPadding,
            16,
          ),
          child: FilledButton(
            onPressed: _save,
            style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
            child: Text(tr('Zapisz', 'Save')),
          ),
        ),
      ),
    );
  }

  String? get _mainHelper => switch (widget.weeks) {
    final weeks? when weeks.count > 1 => tr(
      'Inny protokół w kolejnych tygodniach zapisz od nowego wiersza, np. '
          '„Tydzień ${weeks.first + 1}: 8 x 2 min, przerwa 2 min Z1”',
      'Put a different protocol for later weeks on a new line, e.g. “Week '
          '${weeks.first + 1}: 8 x 2 min, 2 min Z1 recovery”',
    ),
    _ => null,
  };

  static void _checkEquipmentName(String text) {
    if (text.trim().isEmpty) {
      throw ValidationException(
        tr('Wpisz nazwę sprzętu.', 'Enter the equipment name.'),
      );
    }
  }

  Widget _equipmentChoice(ThemeData theme) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Text(
          tr('Sprzęt', 'Equipment'),
          style: theme.textTheme.bodyMedium,
        ),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final equipment in EnduranceEquipment.values)
            _chip(theme, equipment),
        ],
      ),
    ],
  );

  /// Wygląda jak pola RIR i RPE, tylko z mniejszym napisem.
  Widget _chip(ThemeData theme, EnduranceEquipment equipment) {
    final colors = theme.colorScheme;
    final isSelected = equipment == _equipment;
    return ChoiceChip(
      label: Text(equipment.label),
      selected: isSelected,
      showCheckmark: false,
      backgroundColor: colors.surfaceContainer,
      selectedColor: colors.secondary,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(fieldRadius),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
      labelStyle: theme.textTheme.bodyLarge?.copyWith(
        color: isSelected ? colors.onSecondary : colors.onSurface,
      ),
      onSelected: (_) => setState(() => _equipment = equipment),
    );
  }

  /// Protokół w kolejnych tygodniach tak, jak zrozumiała go aplikacja;
  /// `null`, dopóki części głównej nie da się odczytać.
  Widget? _preview(ThemeData theme) {
    final WeeklyIntervals weekly;
    final EnduranceProtocol protocol;
    try {
      weekly = _readMain(_main.text);
      protocol = EnduranceProtocol(
        warmUp: _readable(_warmUp.text),
        main: weekly.first,
        coolDown: _readable(_coolDown.text),
      );
    } on ValidationException {
      return null;
    }
    final weeks = widget.weeks;
    final starts = [1, for (final change in weekly.changes) change.fromWeek];
    final protocols = [
      protocol,
      for (final change in weekly.changes) protocol.withMain(change.intervals!),
    ];
    return GroupedCard(
      children: [
        for (final (index, protocol) in protocols.indexed)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 18),
            title: Text(
              [
                if (weeks != null && protocols.length > 1)
                  tr(
                    'Od tygodnia ${weeks.first + starts[index] - 1}',
                    'From week ${weeks.first + starts[index] - 1}',
                  ),
                tr('razem ${protocol.total}', '${protocol.total} in total'),
              ].join(' · '),
            ),
            subtitle: TileDescription(protocol.summary),
          ),
        if (weekly.skippedWeeks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(18),
            child: Text(
              tr(
                'Tygodnie spoza tego bloku się nie zapiszą: '
                    '${weekly.skippedWeeks.join(', ')}.',
                'Weeks outside this block will not be saved: '
                    '${weekly.skippedWeeks.join(', ')}.',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  static List<ProtocolPart> _readable(String text) {
    try {
      return parseProtocolParts(text);
    } on ValidationException {
      return const [];
    }
  }
}

/// Krótka ściąga zapisu, rozwijana dotknięciem.
class _NotationHelp extends StatelessWidget {
  const _NotationHelp({required this.hasWeeks});

  final bool hasWeeks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final examples = [
      (tr('Równe interwały', 'Equal intervals'), '6 x 2 min / 2 min Z1'),
      (tr('Ciągły wysiłek', 'Continuous effort'), '40 min 70% HRmax'),
      (tr('Piramida', 'Pyramid'), '4-6-8-6-4 min Z4 / 2 min Z1'),
      (
        tr('Serie interwałów', 'Sets of intervals'),
        '3 x (8 x 30 s / 30 s), 3 min Z1',
      ),
      (tr('Dystans', 'Distance'), '6 x 800 m / 2 min'),
      (
        tr('Intensywność', 'Intensity'),
        tr(
          'Z1–Z5, 70% HRmax, 12 km/h, 200 W, 2:05/500 m, poziom 8. Bez niej: '
              'tempo docelowe',
          'Z1–Z5, 70% HRmax, 12 km/h, 200 W, 2:05/500 m, level 8. Without '
              'it: target pace',
        ),
      ),
      if (hasWeeks)
        (
          tr('Tygodnie', 'Weeks'),
          tr('Tydzień 3: 8 x 2 min / 2 min', 'Week 3: 8 x 2 min / 2 min'),
        ),
    ];
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 18),
        childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        title: Text(tr('Jak zapisać protokół', 'How to write a protocol')),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (name, example) in examples)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(example, style: theme.textTheme.bodyLarge),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Miejsce na tabelę skopiowaną z planu PDF.
class _PasteDialog extends StatefulWidget {
  const _PasteDialog();

  @override
  State<_PasteDialog> createState() => _PasteDialogState();
}

class _PasteDialogState extends State<_PasteDialog> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _read() {
    try {
      Navigator.of(context).pop(ProtocolTable.parse(_text.text));
    } on ValidationException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('Wklej protokół', 'Paste a protocol')),
    scrollable: true,
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(
          tr(
            'Skopiuj z planu cały wiersz tabeli: sprzęt, rozgrzewkę, tygodnie, '
                'rozchodzenie i wskazówki.',
            'Copy the whole table row from the plan: equipment, warm-up, '
                'weeks, cooldown and cues.',
          ),
        ),
        TextField(
          controller: _text,
          autofocus: true,
          minLines: 6,
          maxLines: 10,
          keyboardType: TextInputType.multiline,
          inputFormatters: const [CleanTextFormatter()],
          decoration: InputDecoration(
            fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            hintText:
                'Warm-up:\n6 minutes Z2 pace\n'
                'Week 1: 6 x 120s, 120s recovery (Z1 pace)',
            hintMaxLines: 4,
            errorText: _error,
            errorMaxLines: 4,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(tr('Anuluj', 'Cancel')),
      ),
      FilledButton(onPressed: _read, child: Text(tr('Wczytaj', 'Read'))),
    ],
  );
}
