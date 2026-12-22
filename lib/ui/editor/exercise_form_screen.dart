import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/exercise_library.dart';
import '../../domain/formatting.dart';
import '../../domain/int_range.dart';
import '../../domain/plan_notation.dart';
import '../../domain/ramp_up.dart';
import '../../domain/set_result.dart';
import '../../domain/tempo.dart';
import '../../domain/workout.dart';
import '../theme.dart';
import '../widgets/circle_button.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/grouped_card.dart';
import '../widgets/number_field.dart';
import '../widgets/segmented_pills.dart';
import 'clean_text_formatter.dart';
import '../widgets/tile_description.dart';

/// Superseria lub blok, do którego trafi nowe ćwiczenie.
///
/// [position] to jego miejsce w bloku, licząc od 1. Liczba serii i przerwa są
/// w superserii zwykle wspólne, więc formularz bierze je z [previous].
typedef TargetBlock = ({String name, int position, Exercise? previous});

/// Wynik formularza: gotowe ćwiczenie i to, czy od razu dodać następne.
typedef ExerciseFormResult = ({Exercise exercise, bool addAnother});

enum _Kind {
  strength('Powtórzenia', 'Powtórzenia', 'np. 8-10'),
  timed('Czas', 'Czas serii', 'np. 30 s'),
  distance('Dystans', 'Długości toru', 'np. 2-3');

  const _Kind(this.label, this.amountLabel, this.amountHint);

  factory _Kind.of(Exercise exercise) => switch (exercise) {
    StrengthExercise() => strength,
    TimedExercise() => timed,
    DistanceExercise() => distance,
  };

  final String label;

  /// Nazwa i podpowiedź pola z celem serii.
  final String amountLabel;
  final String amountHint;
}

/// Dodawanie lub zmiana jednego ćwiczenia.
///
/// Pola odpowiadają kolumnom tabeli w planie PDF i przyjmują ten sam zapis.
class ExerciseFormScreen extends StatefulWidget {
  const ExerciseFormScreen({
    super.key,
    required this.phase,
    required this.library,
    this.initial,
    this.block,
    this.partners = const [],
  });

  final WorkoutPhase phase;
  final ExerciseLibrary library;

  /// Zmieniane ćwiczenie; `null` przy dodawaniu nowego.
  final Exercise? initial;

  /// Blok dla nowego ćwiczenia; `null`, gdy ma być samodzielne.
  final TargetBlock? block;

  /// Pozostałe ćwiczenia superserii. Liczba serii może się od nich różnić
  /// najwyżej o 1.
  final List<Exercise> partners;

  @override
  State<ExerciseFormScreen> createState() => _ExerciseFormScreenState();
}

class _ExerciseFormScreenState extends State<ExerciseFormScreen> {
  final _form = GlobalKey<FormState>();
  final _nameFocus = FocusNode();

  /// Pola formularza według ich kontrolerów, do ponownego sprawdzania.
  final _fields = <TextEditingController, GlobalKey<FormFieldState<String>>>{};

  final _name = TextEditingController();
  final _sets = TextEditingController();
  final _amount = TextEditingController();
  final _lengthMeters = TextEditingController(text: '10');
  final _pace = TextEditingController();
  final _reserve = TextEditingController();
  final _rest = TextEditingController();
  final _sideRest = TextEditingController();
  final _group = TextEditingController();
  final _rampUp = TextEditingController();
  final _bar = TextEditingController();
  final _weightStep = TextEditingController(
    text: formatWeight(Exercise.defaultWeightStepKg),
  );
  final _notes = TextEditingController();

  _Kind _kind = _Kind.strength;
  bool _perSide = false;

  /// Strona, od której zaczyna się każdą serię; `null`: wybiera ćwiczący.
  Side? _startSide;
  late bool _tracksWeight = _isMain;
  bool _usesBodyweight = false;
  bool _isIsolation = false;
  ProgressionMode _progression = ProgressionMode.auto;

  /// Błąd, którego nie da się przypisać do jednego pola.
  String? _error;

  /// Stan formularza po otwarciu, żeby wykryć niezapisane zmiany.
  late final String _untouched;

  bool get _isMain => widget.phase == WorkoutPhase.main;
  bool get _isNew => widget.initial == null;
  bool get _hasRampUp => _isMain && _kind == _Kind.strength && _tracksWeight;

  List<TextEditingController> get _controllers => [
    _name,
    _sets,
    _amount,
    _lengthMeters,
    _pace,
    _reserve,
    _rest,
    _sideRest,
    _group,
    _rampUp,
    _bar,
    _weightStep,
    _notes,
  ];

  @override
  void initState() {
    super.initState();
    _sets.text = _isMain ? '3' : '1';
    if (widget.initial case final exercise?) _fill(exercise);
    _applyBlock();
    _untouched = _snapshot();
    _rampUp.addListener(_suggestBar);
    _rest.addListener(_splitRest);
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    _nameFocus.dispose();
    super.dispose();
  }

  void _applyBlock() {
    final block = widget.block;
    if (block == null) return;
    _group.text = block.name;
    final previous = block.previous;
    if (previous == null) return;
    _sets.text = '${previous.sets}';
    if (previous.hasRest) _rest.text = formatDuration(previous.rest);
  }

  /// Podpowiedź wypełnia formularz, ale nie przenosi ćwiczenia do superserii,
  /// w której było w innym planie.
  void _fillFromLibrary(Exercise exercise) => setState(() {
    _fill(exercise);
    if (_isMain) _group.clear();
    _applyBlock();
  });

  String get _title => switch (widget.block) {
    final block? => 'Ćwiczenie ${block.position} · ${block.name}',
    null => _isNew ? 'Nowe ćwiczenie' : 'Ćwiczenie',
  };

  String _snapshot() => [
    for (final controller in _controllers) controller.text,
    _kind,
    _perSide,
    _startSide,
    _tracksWeight,
    _usesBodyweight,
    _isIsolation,
    _progression,
  ].join('\u0000');

  void _fill(Exercise exercise) {
    _kind = _Kind.of(exercise);
    _name.text = exercise.name;
    _sets.text = '${exercise.sets}';
    _reserve.text = exercise.reserveText;
    _isIsolation = exercise.isIsolation;
    _rest.text = exercise.hasRest ? formatDuration(exercise.rest) : '';
    _sideRest.text = exercise.hasSideRest
        ? formatDuration(exercise.sideRest)
        : '';
    _group.text = exercise.group ?? '';
    _notes.text = exercise.notes.map((note) => '- $note').join('\n');
    _pace.text = exercise.pace ?? '';
    _perSide = exercise.perSide;
    _startSide = exercise.startSide;
    _tracksWeight = exercise.tracksWeight;
    _usesBodyweight = exercise.usesBodyweight;
    _weightStep.text = formatWeight(exercise.weightStepKg);
    _rampUp.text = exercise.rampUp?.toString() ?? '';
    _bar.text = switch (exercise.rampUp?.barKg) {
      final bar? => formatWeight(bar),
      null => '',
    };
    switch (exercise) {
      case StrengthExercise(:final reps, :final progression):
        _amount.text = reps.toString();
        _progression = progression;
      case TimedExercise(:final duration):
        _amount.text = formatDuration(duration);
      case DistanceExercise(:final lengths, :final lengthMeters):
        _amount.text = lengths.toString();
        _lengthMeters.text = '$lengthMeters';
    }
  }

  /// Podpowiada zwykłą sztangę, gdy plan zaczyna od serii z samą sztangą.
  void _suggestBar() {
    if (_bar.text.isEmpty && RegExp('bar|sztang').hasMatch(_rampUp.text)) {
      _bar.text = '20';
    }
    // Pole z ciężarem sztangi pojawia się i znika razem z seriami.
    setState(() {});
  }

  /// Rozdziela opis przerw wklejony z planu na dwa pola: między stronami i po
  /// serii.
  void _splitRest() {
    final RestTimes times;
    try {
      times = parseRest(_rest.text);
    } on ValidationException {
      return;
    }
    final sideRest = times.sideRest;
    if (sideRest == null || times.rest == Duration.zero) return;
    setState(() {
      _perSide = true;
      _sideRest.text = formatDuration(sideRest);
      _rest.text = formatDuration(times.rest);
    });
  }

  GlobalKey<FormFieldState<String>> _keyOf(TextEditingController controller) =>
      _fields.putIfAbsent(controller, GlobalKey.new);

  /// Po każdej zmianie sprawdza od nowa pola, które pokazują błąd. Poprawka
  /// w jednym polu może usunąć błąd w innym: liczba serii decyduje o tym, ile
  /// wartości RIR jest poprawne.
  void _refreshErrors() {
    for (final field in _fields.values) {
      final state = field.currentState;
      if (state != null && state.hasError) state.validate();
    }
  }

  void _changeKind(_Kind kind) => setState(() {
    _kind = kind;
    _amount.clear();
    _pace.clear();
  });

  Exercise _build() {
    final name = _name.text.trim();
    final sets = _checkSets(_sets.text);
    final rest = _parseOptionalRest(_rest.text);
    final sideRest = _perSide && _isMain
        ? _parseOptionalRest(_sideRest.text)
        : Duration.zero;
    final startSide = _perSide && _isMain ? _startSide : null;
    final reserve = parseReservePlan(_reserve.text);
    final isIsolation = _isMain && _isIsolation;
    final usesBodyweight =
        _isMain && _kind == _Kind.strength && _usesBodyweight;
    final weightStep = _isMain && _tracksWeight
        ? _parseWeightStep(_weightStep.text)
        : Exercise.defaultWeightStepKg;
    final group = _group.text.trim().isEmpty ? null : _group.text.trim();
    final notes = parseNotes(_notes.text);
    final pace = _pace.text.trim();
    return switch (_kind) {
      _Kind.strength => StrengthExercise(
        name: name,
        reps: IntRange.parse(_amount.text),
        tempo: pace.isEmpty || pace == '-' ? null : Tempo.parse(pace),
        rampUp: _hasRampUp && _rampUp.text.trim().isNotEmpty
            ? RampUp.parse(_rampUp.text, barKg: _parseBar(_bar.text))
            : null,
        sets: sets,
        rest: rest,
        sideRest: sideRest,
        perSide: _perSide,
        startSide: startSide,
        tracksWeight: _tracksWeight,
        usesBodyweight: usesBodyweight,
        weightStepKg: weightStep,
        reserveTargets: reserve.targets,
        amrapSets: reserve.amrap,
        isIsolation: isIsolation,
        progression: _isMain && _tracksWeight
            ? _progression
            : ProgressionMode.auto,
        group: group,
        notes: notes,
      ),
      _Kind.timed => TimedExercise(
        name: name,
        duration: parseDuration(_amount.text),
        sets: sets,
        rest: rest,
        sideRest: sideRest,
        perSide: _perSide,
        startSide: startSide,
        tracksWeight: _tracksWeight,
        usesBodyweight: usesBodyweight,
        weightStepKg: weightStep,
        reserveTargets: reserve.targets,
        amrapSets: reserve.amrap,
        isIsolation: isIsolation,
        group: group,
        notes: notes,
      ),
      _Kind.distance => DistanceExercise(
        name: name,
        lengths: IntRange.parse(_amount.text),
        lengthMeters: _parseCount(_lengthMeters.text),
        movement: pace.isEmpty ? null : pace,
        sets: sets,
        rest: rest,
        sideRest: sideRest,
        perSide: _perSide,
        startSide: startSide,
        tracksWeight: _tracksWeight,
        usesBodyweight: usesBodyweight,
        weightStepKg: weightStep,
        reserveTargets: reserve.targets,
        amrapSets: reserve.amrap,
        isIsolation: isIsolation,
        group: group,
        notes: notes,
      ),
    };
  }

  void _save({required bool addAnother}) {
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(invalid.first.context, alignment: 0.1);
      return;
    }
    try {
      final exercise = _build();
      Navigator.of(context).pop((exercise: exercise, addAnother: addAnother));
    } on AppException catch (error) {
      setState(() => _error = error.message);
    }
  }

  Future<void> _leave() async {
    if (_snapshot() != _untouched) {
      final confirmed = await confirm(
        context,
        title: 'Odrzucić zmiany?',
        message: 'To ćwiczenie nie zostało jeszcze zapisane.',
        action: 'Odrzuć',
        cancel: 'Wróć do edycji',
      );
      if (!confirmed) return;
    }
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
        appBar: AppBar(
          toolbarHeight: 64,
          leadingWidth: screenPadding + 44,
          leading: Padding(
            padding: const EdgeInsets.only(left: screenPadding),
            child: Center(
              child: CircleButton(
                icon: Icons.close_rounded,
                tooltip: 'Zamknij bez zapisu',
                onPressed: _leave,
              ),
            ),
          ),
          title: Text(_title),
          // Odstęp po prawej trzyma tytuł na środku.
          actions: const [SizedBox(width: screenPadding + 44)],
        ),
        // Zwykła kolumna zamiast listy: lista nie tworzy pól poza ekranem,
        // więc formularz by ich nie sprawdził.
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _form,
            onChanged: _refreshErrors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                _nameField(),
                SegmentedPills(
                  labels: [for (final kind in _Kind.values) kind.label],
                  selected: _kind.index,
                  onSelected: (index) => _changeKind(_Kind.values[index]),
                ),
                _pair(
                  _field(_sets, 'Serie', check: _checkSets, number: true),
                  _field(
                    _amount,
                    _kind.amountLabel,
                    hint: _kind.amountHint,
                    check: _kind == _Kind.timed
                        ? parseDuration
                        : IntRange.parse,
                  ),
                ),
                if (_kind == _Kind.distance)
                  _field(
                    _lengthMeters,
                    'Długość toru (m)',
                    check: _parseCount,
                    number: true,
                  ),
                if (_isMain) ...[
                  _pair(
                    _field(
                      _reserve,
                      _kind == _Kind.timed ? 'SIR' : 'RIR',
                      hint: _kind == _Kind.strength ? 'np. 2-2-A' : 'np. 2-2-1',
                      check: _checkReserve,
                    ),
                    _field(
                      _rest,
                      'Przerwa',
                      hint: 'np. 3 min',
                      check: _optional(parseRest),
                    ),
                  ),
                  if (_kind == _Kind.strength)
                    _field(
                      _pace,
                      'Tempo',
                      hint: 'np. 20x1',
                      check: _optional(Tempo.parse),
                    ),
                  if (_kind == _Kind.distance)
                    _field(_pace, 'Sposób ruchu', hint: 'np. Normal walk pace'),
                ],
                GroupedCard(
                  children: [
                    if (_isMain)
                      _toggle(
                        'Zapisuj ciężar',
                        _tracksWeight,
                        (value) => _tracksWeight = value,
                      ),
                    if (_isMain && _kind == _Kind.strength)
                      _toggle(
                        'Z masą ciała',
                        _usesBodyweight,
                        (value) => _usesBodyweight = value,
                        subtitle:
                            'Np. podciąganie, dipy. Ciężar to wtedy obciążenie, '
                            'a 1RM liczy się z masą ciała.',
                      ),
                    if (_isMain)
                      _toggle(
                        'Izolowane',
                        _isIsolation,
                        (value) => _isIsolation = value,
                        subtitle:
                            'Np. wznosy bokiem. Na lżejszym tygodniu aplikacja '
                            'je pomija.',
                      ),
                    _toggle(
                      'Osobno na każdą stronę',
                      _perSide,
                      (value) => _perSide = value,
                    ),
                  ],
                ),
                if (_isMain && _tracksWeight)
                  _field(
                    _weightStep,
                    'Skok ciężaru (kg)',
                    helper:
                        'O tyle aplikacja podbije ciężar, gdy zrobisz górę '
                        'zakresu, np. 1,25 w podciąganiu',
                    check: _parseWeightStep,
                    number: true,
                  ),
                if (_isMain && _tracksWeight && _kind == _Kind.strength)
                  _progressionChoice(context),
                if (_isMain && _perSide) ...[
                  _field(
                    _sideRest,
                    'Przerwa między stronami (opcjonalnie)',
                    hint: 'np. 1 min',
                    helper: 'Po drugiej stronie obowiązuje zwykła przerwa',
                    check: _optional(parseRest),
                  ),
                  _startSideChoice(context),
                ],
                if (_hasRampUp) ...[
                  _field(
                    _rampUp,
                    'Serie rozgrzewkowe (opcjonalnie)',
                    hint: 'np. 10 bar, 6 @ 60%, 3 @ 80%',
                    helper:
                        'bar = sama sztanga, BW = masa ciała, '
                        '% = część ciężaru docelowego',
                    check: _optional(_checkRampUp),
                    lines: 2,
                  ),
                  if (_rampUp.text.trim().isNotEmpty)
                    _field(
                      _bar,
                      'Ciężar sztangi (kg)',
                      helper: 'Zostaw puste, gdy ćwiczenie jest bez sztangi',
                      check: _checkBar,
                      number: true,
                    ),
                ],
                // W części głównej superserię tworzy się na liście ćwiczeń.
                if (!_isMain)
                  _field(
                    _group,
                    'Blok (opcjonalnie)',
                    hint: 'np. Dynamic Stretching',
                  ),
                _field(
                  _notes,
                  'Opis i uwagi (opcjonalnie)',
                  helper:
                      'Każda uwaga od myślnika. Tekst z PDF możesz wkleić '
                      'bez poprawiania złamanych wierszy.',
                  lines: 4,
                ),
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
          child: Row(
            spacing: 10,
            children: [
              // Superseria ma co najmniej dwa ćwiczenia, więc po pierwszym od
              // razu otwiera się drugie.
              if (widget.block?.position == 1)
                Expanded(
                  child: FilledButton(
                    onPressed: () => _save(addAnother: true),
                    style: _buttonStyle,
                    child: _buttonLabel('Zapisz i dodaj drugie ćwiczenie'),
                  ),
                )
              else ...[
                if (_isNew)
                  Expanded(
                    flex: 3,
                    child: FilledButton.tonal(
                      onPressed: () => _save(addAnother: true),
                      style: _buttonStyle,
                      child: _buttonLabel('Zapisz i dodaj następne'),
                    ),
                  ),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () => _save(addAnother: false),
                    style: _buttonStyle,
                    child: _buttonLabel(
                      widget.block == null ? 'Zapisz' : 'Zapisz i zakończ',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static final _buttonStyle = FilledButton.styleFrom(
    minimumSize: const Size(64, 56),
    padding: const EdgeInsets.symmetric(horizontal: 14),
  );

  static Widget _buttonLabel(String text) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text));

  /// Strona, od której zaczyna się każdą serię, np. słabsza.
  Widget _progressionChoice(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text('Asystent progresji', style: theme.textTheme.bodyMedium),
        ),
        SegmentedPills(
          labels: const ['Auto', 'Podwójna', 'Do RIR'],
          selected: _progression.index,
          onSelected: (index) =>
              setState(() => _progression = ProgressionMode.values[index]),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            switch (_progression) {
              ProgressionMode.auto =>
                'Przy zakresie, np. 8–12: najpierw powtórzenia, potem ciężar. '
                    'Przy np. 5 z RIR: ciężar z szacunku 1RM.',
              ProgressionMode.doubleProgression =>
                'Najpierw powtórzenia do górnej granicy zakresu, potem '
                    'ciężar.',
              ProgressionMode.loadToReserve =>
                'Ciężar z szacunku 1RM na górną granicę zakresu przy RIR '
                    'z planu.',
            },
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _startSideChoice(BuildContext context) {
    final theme = Theme.of(context);
    const choices = [null, Side.left, Side.right];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text('Zaczynaj od strony', style: theme.textTheme.bodyMedium),
        ),
        SegmentedPills(
          labels: const ['Dowolnej', 'Lewej', 'Prawej'],
          selected: choices.indexOf(_startSide),
          onSelected: (index) => setState(() => _startSide = choices[index]),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            'Np. od słabszej, gdy strony się różnią',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  /// Nazwa z podpowiedziami. Wybranie podpowiedzi wypełnia cały formularz,
  /// dlatego pojawiają się tylko przy dodawaniu nowego ćwiczenia.
  Widget _nameField() => Autocomplete<Exercise>(
    textEditingController: _name,
    focusNode: _nameFocus,
    displayStringForOption: (exercise) => exercise.name,
    optionsBuilder: (value) =>
        _isNew ? widget.library.search(value.text) : const [],
    onSelected: _fillFromLibrary,
    fieldViewBuilder: (_, controller, focusNode, _) => TextFormField(
      key: _keyOf(controller),
      controller: controller,
      focusNode: focusNode,
      autofocus: _isNew,
      textCapitalization: TextCapitalization.sentences,
      inputFormatters: const [CleanTextFormatter(singleLine: true)],
      decoration: InputDecoration(
        labelText: 'Nazwa ćwiczenia',
        helperText: _isNew ? 'Podpowiada ćwiczenia z Twoich planów' : null,
      ),
      validator: (text) =>
          (text ?? '').trim().isEmpty ? 'Wpisz nazwę ćwiczenia.' : null,
    ),
  );

  Widget _pair(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      Expanded(child: left),
      Expanded(child: right),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    String? helper,
    void Function(String text)? check,
    bool number = false,
    int lines = 1,
  }) => TextFormField(
    key: _keyOf(controller),
    controller: controller,
    onTap: number ? () => selectAll(controller) : null,
    minLines: lines,
    maxLines: lines == 1 ? 1 : lines * 3,
    keyboardType: number
        ? const TextInputType.numberWithOptions(decimal: true)
        : lines == 1
        ? TextInputType.text
        : TextInputType.multiline,
    autovalidateMode: AutovalidateMode.onUnfocus,
    inputFormatters: [CleanTextFormatter(singleLine: lines == 1)],
    decoration: InputDecoration(
      labelText: label,
      // Podpowiedź zapisu ma być widoczna, zanim ktoś kliknie pole.
      floatingLabelBehavior: FloatingLabelBehavior.always,
      hintText: hint,
      helperText: helper,
      helperMaxLines: 3,
      errorMaxLines: 3,
      alignLabelWithHint: true,
    ),
    validator: check == null ? null : (text) => _messageFrom(check, text ?? ''),
  );

  Widget _toggle(
    String label,
    bool value,
    void Function(bool) assign, {
    String? subtitle,
  }) => SwitchListTile(
    contentPadding: const EdgeInsets.only(left: 18, right: 12),
    title: Text(label),
    subtitle: subtitle == null ? null : TileDescription(subtitle),
    value: value,
    onChanged: (value) => setState(() => assign(value)),
  );

  /// Uruchamia regułę z warstwy domenowej i zwraca jej komunikat o błędzie.
  static String? _messageFrom(void Function(String text) check, String text) {
    try {
      check(text);
      return null;
    } on ValidationException catch (error) {
      return error.message;
    }
  }

  static void Function(String text) _optional(
    void Function(String text) check,
  ) => (text) {
    if (text.trim().isNotEmpty && text.trim() != '-') check(text);
  };

  static Duration _parseOptionalRest(String text) =>
      text.trim().isEmpty || text.trim() == '-'
      ? Duration.zero
      : parseRest(text).rest;

  int _checkSets(String text) {
    final sets = _parseCount(text);
    if (_isMain) {
      for (final partner in widget.partners) {
        if ((sets - partner.sets).abs() > 1) {
          throw ValidationException(
            'W superserii liczba serii może się różnić najwyżej o 1, '
            'a „${partner.name}” ma ${partner.sets}.',
          );
        }
      }
    }
    return sets;
  }

  static int _parseCount(String text) {
    final count = int.tryParse(text.trim());
    if (count == null || count < 1 || count > 99) {
      throw const ValidationException('Podaj liczbę od 1 do 99.');
    }
    return count;
  }

  static double? _parseBar(String text) {
    if (text.trim().isEmpty) return null;
    return parseNumber(text) ??
        (throw const ValidationException('Ciężar sztangi: wpisz liczbę.'));
  }

  static double _parseWeightStep(String text) {
    final step = parseNumber(text);
    if (step == null || step <= 0 || step > 50) {
      throw const ValidationException('Skok ciężaru: wpisz od 0 do 50 kg.');
    }
    return step;
  }

  void _checkReserve(String text) {
    final reserve = parseReservePlan(text);
    if (reserve.amrap.isNotEmpty && _kind != _Kind.strength) {
      throw const ValidationException(
        'AMRAP (A) tylko w ćwiczeniach na powtórzenia.',
      );
    }
    final count = reserve.targets.length;
    final sets = int.tryParse(_sets.text.trim());
    if (count > 1 && sets != null && count != sets) {
      throw ValidationException(
        'Podaj 1 wartość albo $sets, po jednej na serię.',
      );
    }
  }

  /// Sprawdza sam zapis serii. Ciężar sztangi sprawdza osobne pole.
  void _checkRampUp(String text) => RampUp.parse(text, barKg: 20);

  void _checkBar(String text) {
    final bar = _parseBar(text);
    if (_messageFrom(_checkRampUp, _rampUp.text) == null) {
      RampUp.parse(_rampUp.text, barKg: bar);
    }
  }
}
