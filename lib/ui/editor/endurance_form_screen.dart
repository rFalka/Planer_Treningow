import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_equipment.dart';
import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/exercise_library.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/plan_block.dart';
import '../../domain/plan_notation.dart';
import '../../domain/protocol_draft.dart';
import '../protocol/protocol_editor.dart';
import '../theme.dart';
import '../widgets/choice_pill.dart';
import '../widgets/number_field.dart';
import 'discard_guard.dart';
import 'form_bar.dart';
import 'form_errors.dart';
import 'paste_protocol_dialog.dart';
import 'plan_field.dart';
import 'undo_messenger.dart';

/// Dodawanie lub zmiana treningu wytrzymałościowego.
///
/// Protokół składa się z komórek, a w planie z tygodniami część główną da się
/// zmienić od wybranego tygodnia. Tabelę z planu PDF można wkleić w całości.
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

class _EnduranceFormScreenState extends State<EnduranceFormScreen>
    with UndoMessenger {
  final _form = GlobalKey<FormState>();
  final _nameKey = GlobalKey<FormFieldState<String>>();
  final _nameFocus = FocusNode();
  final _name = TextEditingController();
  final _equipmentName = TextEditingController();
  final _incline = TextEditingController();
  final _notes = TextEditingController();
  EnduranceEquipment _equipment = EnduranceEquipment.treadmill;
  ProtocolDraft _draft = ProtocolDraft();

  /// Tydzień bloku widoczny w komórkach, od 1.
  int _week = 1;

  /// Tygodnie z wklejonej tabeli, których nie ma w tym bloku.
  Set<int> _skippedWeeks = const {};
  String? _error;
  late final String _untouched;

  List<TextEditingController> get _controllers => [
    _name,
    _equipmentName,
    _incline,
    _notes,
  ];

  bool get _isNew => widget.initial == null;

  @override
  void initState() {
    super.initState();
    if (widget.initial case final exercise?) _fill(exercise);
    _untouched = _snapshot();
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    _nameFocus.dispose();
    super.dispose();
  }

  String _snapshot() => [
    for (final controller in _controllers) controller.text,
    _equipment,
    _draft,
  ].join('\u0000');

  void _fill(EnduranceExercise exercise) {
    _name.text = exercise.name;
    _equipment = exercise.equipment;
    _equipmentName.text = exercise.equipmentName;
    _incline.text = switch (exercise.incline) {
      final incline? => formatNumber(incline),
      null => '',
    };
    _draft = ProtocolDraft.of(
      exercise.protocol,
      changes: exercise.changes,
      weeks: widget.weeks,
    );
    _week = 1;
    _notes.text = exercise.notes.map((note) => '- $note').join('\n');
  }

  /// Rozdziela wklejoną tabelę z planu na pola i komórki. Puste miejsca
  /// tabeli nie kasują tego, co już wpisano.
  Future<void> _paste() async {
    final pasted = await showPasteProtocolDialog(context, weeks: widget.weeks);
    if (pasted == null) return;
    final (:table, :warmUp, :main, :coolDown) = pasted;
    setState(() {
      if (table.equipment case final equipment?) _equipment = equipment;
      if (table.incline case final incline?) {
        _incline.text = formatNumber(incline);
      }
      if (table.name.isNotEmpty) _name.text = table.name;
      _draft = _draft.copyWith(
        warmUp: warmUp.isEmpty ? null : ProtocolDraft.segmentsOf(warmUp),
        main: WeeklyDraft.of(
          main.first,
          main.changes,
          weeks: widget.weeks?.count ?? 1,
        ),
        coolDown: coolDown.isEmpty ? null : ProtocolDraft.segmentsOf(coolDown),
      );
      _week = 1;
      _skippedWeeks = main.skippedWeeks;
      if (table.notes.isNotEmpty) {
        _notes.text = table.notes.map((note) => '- $note').join('\n');
      }
    });
  }

  static double? _readIncline(String text) => text.trim().isEmpty
      ? null
      : parseNumber(text.replaceAll('%', '')) ??
            (throw ValidationException(
              tr('Nachylenie: wpisz liczbę.', 'Incline: enter a number.'),
            ));

  EnduranceExercise _build() => EnduranceExercise(
    name: _name.text.trim(),
    equipment: _equipment,
    equipmentName: _equipment == EnduranceEquipment.other
        ? _equipmentName.text.trim()
        : '',
    incline: _equipment.hasIncline ? _readIncline(_incline.text) : null,
    protocol: _draft.read(),
    notes: parseNotes(_notes.text),
    changes: _draft.main.readChanges(),
  );

  void _save() {
    if (showFormErrors(_form.currentState!)) return;
    // Komórki widać tylko z jednego tygodnia, więc pozostałe sprawdza szkic.
    if (_draft.main.firstInvalidWeek case final week?) {
      setState(() => _week = week);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showFormErrors(_form.currentState!);
      });
      return;
    }
    try {
      Navigator.of(context).pop(_build());
    } on AppException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DiscardGuard(
      hasChanges: () => _snapshot() != _untouched,
      message: tr(
        'Ten trening nie został jeszcze zapisany.',
        'This workout has not been saved yet.',
      ),
      child: withMessenger(
        Scaffold(
          appBar: FormBar(title: tr('Wytrzymałość', 'Endurance')),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  _pasteRow(theme),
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
                  const SizedBox(height: 4),
                  ProtocolEditor(
                    draft: _draft,
                    onChanged: (draft) => setState(() => _draft = draft),
                    weeks: widget.weeks,
                    week: _week,
                    onWeekSelected: (week) => setState(() => _week = week),
                  ),
                  const SizedBox(height: 4),
                  PlanField(
                    controller: _notes,
                    label: tr('Wskazówki (opcjonalnie)', 'Cues (optional)'),
                    helper: tr(
                      'Widać je w trakcie odliczania. Każda od myślnika.',
                      'Shown during the countdown. Start each with a dash.',
                    ),
                    lines: 4,
                  ),
                  if (_error case final error?)
                    Text(
                      error,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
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
      ),
    );
  }

  /// Mały przycisk dla tych, którzy przenoszą plan z PDF, i ostrzeżenie
  /// o tygodniach, które się nie zmieściły.
  Widget _pasteRow(ThemeData theme) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextButton.icon(
        onPressed: _paste,
        icon: const Icon(Icons.content_paste_rounded),
        label: Text(tr('Wklej protokół z PDF', 'Paste a protocol from PDF')),
      ),
      if (_skippedWeeks.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            tr(
              'Tygodnie spoza tego bloku się nie zapiszą: '
                  '${_skippedWeeks.join(', ')}.',
              'Weeks outside this block will not be saved: '
                  '${_skippedWeeks.join(', ')}.',
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
    ],
  );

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
            ChoicePill(
              label: equipment.label,
              isSelected: equipment == _equipment,
              onTap: () => setState(() => _equipment = equipment),
            ),
        ],
      ),
    ],
  );
}
