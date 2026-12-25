import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/exercise_library.dart';
import '../../domain/formatting.dart';
import '../../domain/int_range.dart';
import '../../domain/language.dart';
import '../../domain/list_editing.dart';
import '../../domain/plan_block.dart';
import '../../domain/plan_notation.dart';
import '../../domain/ramp_up.dart';
import '../../domain/ramp_up_draft.dart';
import '../../domain/set_pattern/pyramid_draft.dart';
import '../../domain/set_result.dart';
import '../../domain/side_sets.dart';
import '../../domain/tempo.dart';
import '../../domain/week_change.dart';
import '../../domain/workout.dart';
import '../theme.dart';
import '../widgets/grouped_card.dart';
import '../widgets/number_field.dart';
import '../widgets/segmented_pills.dart';
import '../widgets/tile_description.dart';
import 'discard_guard.dart';
import 'form_bar.dart';
import 'form_errors.dart';
import 'plan_field.dart';
import 'pyramid_change_screen.dart';
import 'pyramid_rows.dart';
import 'ramp_up_rows.dart';
import 'special_goal.dart';
import 'special_kind.dart';
import 'week_change_dialog.dart';

/// Superseria lub blok, do którego trafi nowe ćwiczenie.
///
/// [position] to jego miejsce w bloku, licząc od 1. Liczba serii i przerwa są
/// w superserii zwykle wspólne, więc formularz bierze je z [previous].
typedef TargetBlock = ({String name, int position, Exercise? previous});

/// Wynik formularza: gotowe ćwiczenie i to, czy od razu dodać następne.
typedef ExerciseFormResult = ({Exercise exercise, bool addAnother});

enum _Kind {
  strength,
  timed,
  distance;

  /// `null`, gdy cel ma własne pola z menu „Specjalistyczne”.
  static _Kind? of(Exercise exercise) => switch (exercise) {
    StrengthExercise() => strength,
    TimedExercise() => timed,
    DistanceExercise() => distance,
    SpecialExercise() || RepTotalExercise() => null,
    EnduranceExercise() => throw ArgumentError(
      'Trening wytrzymałościowy ma osobny formularz.',
    ),
  };

  Measure get measure => switch (this) {
    strength => Measure.reps,
    timed => Measure.seconds,
    distance => Measure.lengths,
  };

  String get label => switch (this) {
    strength => tr('Powtórzenia', 'Reps'),
    timed => tr('Czas', 'Time'),
    distance => tr('Dystans', 'Distance'),
  };

  /// Nazwa i podpowiedź pola z celem serii.
  String get amountLabel => switch (this) {
    strength => tr('Powtórzenia', 'Reps'),
    timed => tr('Czas serii', 'Set time'),
    distance => tr('Długości toru', 'Lane lengths'),
  };
  String get amountHint => switch (this) {
    strength => tr('np. 8-10', 'e.g. 8-10'),
    timed => tr('np. 30 s', 'e.g. 30 s'),
    distance => tr('np. 2-3', 'e.g. 2-3'),
  };
}

/// Dodawanie lub zmiana jednego ćwiczenia.
///
/// Pola odpowiadają kolumnom tabeli w planie PDF i przyjmują ten sam zapis.
/// Technika specjalistyczna ma zamiast powtórzeń i tempa własne pola.
class ExerciseFormScreen extends StatefulWidget {
  ExerciseFormScreen({
    super.key,
    required this.phase,
    required this.library,
    this.initial,
    this.block,
    this.partners = const [],
    this.weeks,
    SpecialKind? special,
  }) : special = special ?? SpecialKind.ofExercise(initial);

  final WorkoutPhase phase;
  final ExerciseLibrary library;

  /// Tygodnie bloku, w którym jest ćwiczenie; `null`, gdy plan nie ma
  /// tygodni.
  final BlockWeeks? weeks;

  /// Zmieniane ćwiczenie; `null` przy dodawaniu nowego.
  final Exercise? initial;

  /// Technika specjalistyczna; `null` w zwykłym ćwiczeniu.
  final SpecialKind? special;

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
  final _leftSets = TextEditingController();
  final _rightSets = TextEditingController();
  final _amount = TextEditingController();
  final _lengthMeters = TextEditingController(text: '10');
  final _pace = TextEditingController();
  final _reserve = TextEditingController();
  final _rest = TextEditingController();
  final _sideRest = TextEditingController();
  final _group = TextEditingController();
  List<RampSetDraft> _rampUp = const [];
  final _bar = TextEditingController();
  final _weightStep = TextEditingController(
    text: formatWeight(Exercise.defaultWeightStepKg),
  );
  final _notes = TextEditingController();

  /// Pola techniki specjalistycznej, w kolejności [SpecialKind.fields].
  late final _technique = [
    if (_special case final special?)
      for (final text in special.write(special.example))
        TextEditingController(text: text),
  ];

  /// Serie piramidy; `null` w każdym innym ćwiczeniu.
  late PyramidDraft? _pyramid = switch (_special?.example) {
    PyramidGoal(:final reps, :final pyramid) => PyramidDraft.of(pyramid, reps),
    _ => null,
  };

  _Kind _kind = _Kind.strength;
  bool _perSide = false;

  /// Czy każda strona ma swoje pole z liczbą serii. Mogą być w nich też te
  /// same liczby, gdy strony rozejdą się dopiero w późniejszym tygodniu.
  bool _setsDiffer = false;

  /// Strona, od której zaczyna się każdą serię; `null`: wybiera ćwiczący.
  Side? _startSide;
  late bool _tracksWeight = _isMain;
  bool _usesBodyweight = false;
  bool _isIsolation = false;
  ProgressionMode _progression = ProgressionMode.auto;
  List<WeekChange> _changes = const [];

  /// Błąd, którego nie da się przypisać do jednego pola.
  String? _error;

  /// Stan formularza po otwarciu, żeby wykryć niezapisane zmiany.
  late final String _untouched;

  bool get _isMain => widget.phase == WorkoutPhase.main;
  bool get _isNew => widget.initial == null;
  SpecialKind? get _special => widget.special;
  Measure get _measure => _special?.measure ?? _kind.measure;
  bool get _hasReps => _measure == Measure.reps;
  bool get _hasReserve => _special?.hasReserve ?? true;
  bool get _hasRampUp =>
      _isMain && _hasReps && _tracksWeight && _pyramid == null;
  bool get _hasSideSets => _isMain && _perSide && _setsDiffer;

  /// Zwykłe serie na powtórzenia, także ciężkie i lżejsze: z tempem
  /// i AMRAP-em.
  bool get _hasPlainSets => _special?.hasPlainSets ?? _kind == _Kind.strength;

  /// Czy o ciężarze decyduje zakres powtórzeń, więc można wybrać, jak go
  /// podnosić.
  bool get _hasProgression =>
      _hasPlainSets && _tracksWeight && _special != SpecialKind.repTotal;

  /// Czy serie mają własne pole, a nie są częścią pól techniki.
  bool get _hasSetsField => !(_special?.countsSets ?? false);
  String get _reserveLabel => _measure.reserveLabel;

  List<TextEditingController> get _controllers => [
    _name,
    _sets,
    _leftSets,
    _rightSets,
    _amount,
    _lengthMeters,
    _pace,
    _reserve,
    _rest,
    _sideRest,
    _group,
    _bar,
    _weightStep,
    _notes,
    ..._technique,
  ];

  @override
  void initState() {
    super.initState();
    _sets.text = _isMain ? '${_special?.usualSets ?? 3}' : '1';
    if (_special?.usualRest case final rest? when rest > Duration.zero) {
      _rest.text = formatDuration(rest);
    }
    if (widget.initial case final exercise?) _fill(exercise);
    _applyBlock();
    _untouched = _snapshot();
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
    _ when _special != null => _special!.label,
    final block? => tr(
      'Ćwiczenie ${block.position} · ${block.name}',
      'Exercise ${block.position} · ${block.name}',
    ),
    null =>
      _isNew
          ? tr('Nowe ćwiczenie', 'New exercise')
          : tr('Ćwiczenie', 'Exercise'),
  };

  String _snapshot() => [
    for (final controller in _controllers) controller.text,
    _kind,
    _perSide,
    _setsDiffer,
    _startSide,
    _tracksWeight,
    _usesBodyweight,
    _isIsolation,
    _progression,
    _rampUp,
    _pyramid,
    for (final change in _changes) '${change.fromWeek}: ${change.describe()}',
  ].join('\u0000');

  /// Wypełnia formularz ćwiczeniem [exercise]. Gdy różni się od formularza
  /// techniką, np. zwykły przysiad w formularzu klastra, serie, cel i RIR
  /// zostają, bo znaczą co innego.
  void _fill(Exercise exercise) {
    if (SpecialKind.ofExercise(exercise) == _special) _fillGoal(exercise);
    _name.text = exercise.name;
    _isIsolation = exercise.isIsolation;
    _sideRest.text = exercise.hasSideRest
        ? formatDuration(exercise.sideRest)
        : '';
    _group.text = exercise.group ?? '';
    _notes.text = exercise.notes.map((note) => '- $note').join('\n');
    _perSide = exercise.perSide;
    _startSide = exercise.startSide;
    _tracksWeight = exercise.tracksWeight || (_special?.needsWeight ?? false);
    _usesBodyweight = exercise.usesBodyweight;
    _weightStep.text = formatWeight(exercise.weightStepKg);
    _rampUp = [
      for (final set in exercise.rampUp?.sets ?? const <RampSet>[])
        RampSetDraft.of(set),
    ];
    _bar.text = switch (exercise.rampUp?.barKg) {
      final bar? => formatWeight(bar),
      null => '',
    };
  }

  /// Serie, cel serii, RIR, przerwa i zmiany w kolejnych tygodniach.
  void _fillGoal(Exercise exercise) {
    _kind = _Kind.of(exercise) ?? _kind;
    _sets.text = '${exercise.sets}';
    _leftSets.text = '${exercise.setsOn(Side.left)}';
    _rightSets.text = '${exercise.setsOn(Side.right)}';
    _setsDiffer =
        exercise.sideSets != null ||
        exercise.changes.any((change) => change.sideSets != null);
    if (_hasReserve) _reserve.text = exercise.reserveText;
    _rest.text = exercise.hasRest ? formatDuration(exercise.rest) : '';
    _changes = exercise.changes;
    _pace.text = exercise.pace ?? '';
    if (SpecialGoal.of(exercise) case final goal?) _fillTechnique(goal);
    switch (exercise) {
      case StrengthExercise(:final reps, :final progression):
        _amount.text = reps.toString();
        _progression = progression;
      case TimedExercise(:final duration):
        _amount.text = formatDuration(duration);
      case DistanceExercise(:final lengths, :final lengthMeters):
        _amount.text = lengths.toString();
        _lengthMeters.text = '$lengthMeters';
      case SpecialExercise() || RepTotalExercise() || EnduranceExercise():
        // Cel ma swoje pola, a wytrzymałość osobny formularz.
        break;
    }
  }

  void _fillTechnique(SpecialGoal goal) {
    if (goal case PyramidGoal(:final reps, :final pyramid)) {
      _pyramid = PyramidDraft.of(pyramid, reps);
    }
    for (final (index, text) in _special!.write(goal).indexed) {
      _technique[index].text = text;
    }
  }

  /// Przy serii z samą sztangą od razu podpowiada zwykłą.
  void _setRampUp(List<RampSetDraft> sets) => setState(() {
    final hadBar = _usesBar;
    _rampUp = sets;
    if (_usesBar && !hadBar && _bar.text.isEmpty) _bar.text = '20';
  });

  bool get _usesBar => _rampUp.any((set) => set.unit == RampUnit.bar);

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

  void _changeKind(_Kind kind) {
    if (kind == _kind) return;
    setState(() {
      _kind = kind;
      _amount.clear();
      _pace.clear();
      _changes = [for (final change in _changes) ?change.withoutAmount()];
    });
  }

  /// Włącza i wyłącza osobne pola serii. Na start obie strony mają tyle, ile
  /// było serii, a po powrocie do jednego pola zostaje większa liczba.
  void _setSetsDiffer(bool value) {
    if (value) {
      _leftSets.text = _rightSets.text = _sets.text;
    } else {
      if (_plannedSets case final sets?) _sets.text = '$sets';
      _changes = [for (final change in _changes) change.withoutSides()];
    }
    _setsDiffer = value;
  }

  /// Liczba serii ćwiczenia z formularza; `null`, dopóki pola są puste albo
  /// błędne.
  int? get _plannedSets {
    if (!_hasSetsField) {
      try {
        return _setsOf(_readGoal());
      } on ValidationException {
        return null;
      }
    }
    final counts = [
      for (final field in _hasSideSets ? _sideFields : [_sets])
        int.tryParse(field.text.trim()),
    ];
    return counts.contains(null) ? null : counts.nonNulls.reduce(math.max);
  }

  /// Cel z pól albo wierszy piramidy; `null` w zwykłym ćwiczeniu.
  SpecialGoal? _readGoal() {
    if (_pyramid case final pyramid?) {
      final (:reps, pyramid: read) = pyramid.read();
      return PyramidGoal(reps: reps, pyramid: read);
    }
    return _special?.read(_techniqueTexts);
  }

  /// Liczba serii, gdy jest częścią celu [goal]; `null`, gdy ma osobne pole.
  static int? _setsOf(SpecialGoal? goal) => switch (goal) {
    TopSetGoal(:final sets) || RepTotalGoal(:final sets) => sets,
    PyramidGoal(:final pyramid) => pyramid.setCount,
    TechniqueGoal() || null => null,
  };

  /// RIR z pola [text] dla celu [goal]. Przy ciężkich i lżejszych seriach
  /// wystarczą dwie liczby.
  static ReservePlan _parseReserveFor(SpecialGoal? goal, String text) {
    final plan = parseReservePlan(text);
    return switch (goal) {
      TopSetGoal(:final sets, :final backOff) => spreadReserve(
        plan,
        topSets: backOff.topSets,
        sets: sets,
      ),
      _ => plan,
    };
  }

  /// Ćwiczenie z pól formularza. Zmiany tygodniowe [changes] sprawdza razem
  /// z nim, bo liczba serii decyduje o tym, ile wartości RIR jest poprawne.
  Exercise _build({List<WeekChange>? changes}) {
    changes ??= _changes;
    final name = _name.text.trim();
    final sideSets = _hasSideSets
        ? SideSets.orNull(
            left: _checkSideSets(_leftSets.text),
            right: _checkSideSets(_rightSets.text),
          )
        : null;
    final goal = _readGoal();
    final sets = switch (_setsOf(goal)) {
      final sets? => _checkSets('$sets'),
      null when _hasSideSets => parseCount(_leftSets.text),
      null => _checkSets(_sets.text),
    };
    final rest = _parseOptionalRest(_rest.text);
    final sideRest = _perSide && _isMain
        ? _parseOptionalRest(_sideRest.text)
        : Duration.zero;
    final startSide = _perSide && _isMain ? _startSide : null;
    final reserve = _hasReserve
        ? _parseReserveFor(goal, _reserve.text)
        : parseReservePlan('');
    final isIsolation = _isMain && _isIsolation;
    final usesBodyweight = _isMain && _hasReps && _usesBodyweight;
    final weightStep = _isMain && _tracksWeight
        ? _parseWeightStep(_weightStep.text)
        : Exercise.defaultWeightStepKg;
    final group = _group.text.trim().isEmpty ? null : _group.text.trim();
    final notes = parseNotes(_notes.text);
    final pace = _pace.text.trim();
    final tempo = _hasPlainSets && pace.isNotEmpty && pace != '-'
        ? Tempo.parse(pace)
        : null;
    final rampUp = _hasRampUp
        ? RampSetDraft.readAll(_rampUp, barKg: _parseBar(_bar.text))
        : null;
    if (goal case TechniqueGoal(:final technique)) {
      return SpecialExercise(
        name: name,
        technique: technique,
        rampUp: rampUp,
        sets: sets,
        sideSets: sideSets,
        rest: rest,
        sideRest: sideRest,
        perSide: _perSide,
        startSide: startSide,
        tracksWeight: _tracksWeight,
        usesBodyweight: usesBodyweight,
        weightStepKg: weightStep,
        reserveTargets: reserve.targets,
        isIsolation: isIsolation,
        group: group,
        notes: notes,
        changes: changes,
      );
    }
    if (goal case RepTotalGoal(:final total)) {
      return RepTotalExercise(
        name: name,
        total: total,
        tempo: tempo,
        rampUp: rampUp,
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
        changes: changes,
      );
    }
    return switch (_kind) {
      _Kind.strength => StrengthExercise(
        name: name,
        reps: switch (goal) {
          TopSetGoal(:final reps) || PyramidGoal(:final reps) => reps,
          _ => IntRange.parse(_amount.text),
        },
        pattern: switch (goal) {
          TopSetGoal(:final backOff) => backOff,
          PyramidGoal(:final pyramid) => pyramid,
          _ => null,
        },
        tempo: tempo,
        rampUp: rampUp,
        sets: sets,
        sideSets: sideSets,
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
        progression: _isMain && _hasProgression
            ? _progression
            : ProgressionMode.auto,
        group: group,
        notes: notes,
        changes: changes,
      ),
      _Kind.timed => TimedExercise(
        name: name,
        duration: parseDuration(_amount.text),
        sets: sets,
        sideSets: sideSets,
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
        changes: changes,
      ),
      _Kind.distance => DistanceExercise(
        name: name,
        lengths: IntRange.parse(_amount.text),
        lengthMeters: parseCount(_lengthMeters.text),
        movement: pace.isEmpty ? null : pace,
        sets: sets,
        sideSets: sideSets,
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
        changes: changes,
      ),
    };
  }

  List<String> get _techniqueTexts => [
    for (final field in _technique) field.text,
  ];

  /// Dodaje zmianę od wybranego tygodnia albo poprawia zmianę [index].
  Future<void> _editChange(BlockWeeks weeks, {int? index}) async {
    final initial = index == null ? null : _changes[index];
    final others = index == null ? _changes : _changes.without(index);
    final lastWeek = others.isEmpty ? 1 : others.last.fromWeek;
    final fromWeek = initial?.fromWeek ?? lastWeek + 1;
    final change = _pyramid == null
        ? await _askChange(weeks, fromWeek, initial, others)
        : await _askPyramidChange(weeks, fromWeek, initial, others);
    if (change == null) return;
    setState(
      () =>
          _changes = [...others, change]
            ..sort((a, b) => a.fromWeek.compareTo(b.fromWeek)),
    );
  }

  /// Zmiana całej piramidy, zaczynając od tej z wcześniejszego tygodnia.
  Future<WeekChange?> _askPyramidChange(
    BlockWeeks weeks,
    int fromWeek,
    WeekChange? initial,
    List<WeekChange> others,
  ) => PyramidChangeScreen.show(
    context,
    weeks: weeks,
    fromWeek: fromWeek,
    draft: switch (_goalOf(initial ?? others.lastOrNull)) {
      PyramidGoal(:final reps, :final pyramid) => PyramidDraft.of(
        pyramid,
        reps,
      ),
      _ => _pyramid!,
    },
    build: (fromWeek, draft) {
      final (:reps, :pyramid) = draft.read();
      final change = WeekChange(
        fromWeek: fromWeek,
        range: reps,
        pattern: pyramid,
      );
      _checkChanges([...others, change]);
      return change;
    },
  );

  Future<WeekChange?> _askChange(
    BlockWeeks weeks,
    int fromWeek,
    WeekChange? initial,
    List<WeekChange> others,
  ) => showWeekChangeDialog(
    context,
    weeks: weeks,
    fromWeek: fromWeek,
    fields: [
      for (final side in _setFields)
        (
          label: _setsLabel(side),
          hint: tr('bez zmian', 'unchanged'),
          value: switch (side == null ? initial?.sets : initial?.setsOn(side)) {
            final sets? => '$sets',
            null => '',
          },
        ),
      if (_special case final special?)
        for (final (index, field) in special.fields.indexed)
          (
            label: field.label,
            hint: tr('bez zmian', 'unchanged'),
            value: switch (_goalOf(initial)) {
              final goal? => special.write(goal)[index],
              null => '',
            },
          )
      else
        (
          label: _kind.amountLabel,
          hint: tr('bez zmian', 'unchanged'),
          value: switch (initial) {
            WeekChange(:final range?) => '$range',
            WeekChange(:final duration?) => formatDuration(duration),
            _ => '',
          },
        ),
      if (_hasReserve)
        (
          label: _reserveLabel,
          hint: tr('bez zmian', 'unchanged'),
          value: switch (initial?.reserveText) {
            null => '',
            '' => '-',
            final text => text,
          },
        ),
    ],
    build: (fromWeek, texts) {
      final change = _readChange(fromWeek, texts, others);
      _checkChanges([...others, change]);
      return change;
    },
  );

  /// Strony, które w oknie zmiany mają pole z liczbą serii; `null` to jedno
  /// wspólne pole.
  List<Side?> get _setFields =>
      _hasSideSets ? Side.values : [if (_hasSetsField) null];

  static SpecialGoal? _goalOf(WeekChange? change) =>
      change == null ? null : SpecialGoal.ofChange(change);

  /// Zmiana z pól okna: serii, celu i RIR. Puste pole jednej strony albo
  /// jednej liczby techniki zostawia to, co było wcześniej według [others].
  WeekChange _readChange(
    int fromWeek,
    List<String> texts,
    List<WeekChange> others,
  ) {
    T? read<T>(String text, T Function(String text) parse) =>
        text.trim().isEmpty ? null : parse(text);
    final earlier = [
      for (final change in others)
        if (change.fromWeek < fromWeek) change,
    ]..sort((a, b) => a.fromWeek.compareTo(b.fromWeek));

    final setFields = _setFields.length;
    final sets = [
      for (final text in texts.take(setFields)) read(text, parseCount),
    ];
    final changesSets = sets.any((count) => count != null);
    int setsOn(Side side) =>
        sets[side.index] ??
        earlier.map((change) => change.setsOn(side)).nonNulls.lastOrNull ??
        parseCount(_sideFields[side.index].text);

    final goal = texts
        .skip(setFields)
        .take(texts.length - setFields - (_hasReserve ? 1 : 0))
        .toList();
    final before = switch (earlier.map(_goalOf).nonNulls.lastOrNull) {
      final goal? => _special!.write(goal),
      null => _techniqueTexts,
    };
    final changesGoal = goal.any((text) => text.trim().isNotEmpty);
    // Cel jest też potrzebny, żeby rozpisać RIR na ciężkie i lżejsze serie.
    final special = changesGoal || !_hasSetsField
        ? _special?.read([
            for (final (index, text) in goal.indexed)
              text.trim().isEmpty ? before[index] : text,
          ])
        : null;
    final changed = changesGoal ? special : null;
    final reserve = _hasReserve
        ? read(texts.last, (text) => _parseReserveFor(special, text))
        : null;
    final isTimed = _special == null && _kind == _Kind.timed;
    return WeekChange(
      fromWeek: fromWeek,
      sets: switch (_setsOf(changed)) {
        final sets? => sets,
        null when _hasSideSets && changesSets => setsOn(Side.left),
        null => sets.firstOrNull,
      },
      sideSets: _hasSideSets && changesSets
          ? SideSets.orNull(left: setsOn(Side.left), right: setsOn(Side.right))
          : null,
      range: switch (changed) {
        TopSetGoal(:final reps) => reps,
        _ when _special != null || isTimed => null,
        _ => read(goal.single, IntRange.parse),
      },
      duration: isTimed ? read(goal.single, parseDuration) : null,
      technique: changed is TechniqueGoal ? changed.technique : null,
      pattern: changed is TopSetGoal ? changed.backOff : null,
      total: changed is RepTotalGoal ? changed.total : null,
      reserveTargets: reserve?.targets,
      amrapSets: reserve?.amrap ?? const {},
    );
  }

  /// Pola serii w kolejności stron.
  late final _sideFields = [_leftSets, _rightSets];

  String _setsLabel(Side? side) => switch (side) {
    final side? => tr('Serie: ${side.label}', 'Sets: ${side.label}'),
    null => tr('Serie', 'Sets'),
  };

  /// Zgłasza błąd, gdy ćwiczenie z [changes] jest niemożliwe, np. liczba
  /// wartości RIR nie pasuje do nowej liczby serii. Błędy w samym formularzu
  /// pokażą się przy zapisie ćwiczenia.
  void _checkChanges(List<WeekChange> changes) {
    try {
      _build(changes: const []);
    } on ValidationException {
      return;
    }
    _build(changes: changes);
  }

  void _save({required bool addAnother}) {
    if (showFormErrors(_form.currentState!)) return;
    try {
      final exercise = _build();
      Navigator.of(context).pop((exercise: exercise, addAnother: addAnother));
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
        'To ćwiczenie nie zostało jeszcze zapisane.',
        'This exercise has not been saved yet.',
      ),
      child: Scaffold(
        appBar: FormBar(title: _title),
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
                ExerciseNameField(
                  controller: _name,
                  focusNode: _nameFocus,
                  fieldKey: _keyOf(_name),
                  library: _isNew ? widget.library : null,
                  onSelected: _fillFromLibrary,
                ),
                if (_special case final special?)
                  _TechniqueRules(special.rules)
                else
                  SegmentedPills(
                    labels: [for (final kind in _Kind.values) kind.label],
                    selected: _kind.index,
                    onSelected: (index) => _changeKind(_Kind.values[index]),
                  ),
                ..._goalFields(),
                if (_special == null && _kind == _Kind.distance)
                  _field(
                    _lengthMeters,
                    tr('Długość toru (m)', 'Lane length (m)'),
                    check: parseCount,
                    number: true,
                  ),
                if (_isMain) ...[
                  if (_hasReserve)
                    _pair(
                      _field(
                        _reserve,
                        _reserveLabel,
                        hint: _reserveHint,
                        check: _checkReserve,
                      ),
                      _restField(),
                    )
                  // W piramidzie RIR stoi w wierszach.
                  else if (_hasPlainSets)
                    _pair(_restField(), _tempoField())
                  else
                    _restField(),
                  if (_hasReserve && _hasPlainSets) _tempoField(),
                  if (_special == null && _kind == _Kind.distance)
                    _field(
                      _pace,
                      tr('Sposób ruchu', 'Movement style'),
                      hint: tr('np. Normal walk pace', 'e.g. Normal walk pace'),
                    ),
                  if (widget.weeks case final weeks? when weeks.count > 1)
                    _changesCard(weeks),
                ],
                GroupedCard(
                  children: [
                    if (_isMain && !(_special?.needsWeight ?? false))
                      _toggle(
                        tr('Zapisuj ciężar', 'Record weight'),
                        _tracksWeight,
                        (value) => _tracksWeight = value,
                      ),
                    if (_isMain && _hasReps)
                      _toggle(
                        tr('Z masą ciała', 'With body weight'),
                        _usesBodyweight,
                        (value) => _usesBodyweight = value,
                        subtitle: _hasPlainSets
                            ? tr(
                                'Np. podciąganie, dipy. Ciężar to wtedy '
                                    'obciążenie, a 1RM liczy się z masą ciała.',
                                'E.g. pull-ups, dips. The weight is then the '
                                    'added weight, and 1RM includes body weight.',
                              )
                            : tr(
                                'Np. podciąganie, dipy. Ciężar to wtedy samo '
                                    'obciążenie.',
                                'E.g. pull-ups, dips. The weight is then the '
                                    'added weight only.',
                              ),
                      ),
                    if (_isMain)
                      _toggle(
                        tr('Izolowane', 'Isolation'),
                        _isIsolation,
                        (value) => _isIsolation = value,
                        subtitle: tr(
                          'Np. wznosy bokiem. Na lżejszym tygodniu aplikacja '
                              'je pomija.',
                          'E.g. lateral raises. The app skips them in a deload week.',
                        ),
                      ),
                    _toggle(
                      tr('Osobno na każdą stronę', 'Each side separately'),
                      _perSide,
                      (value) {
                        if (!value) _setSetsDiffer(false);
                        _perSide = value;
                      },
                    ),
                    if (_isMain && _perSide && _hasSetsField)
                      _toggle(
                        tr(
                          'Różna liczba serii na stronę',
                          'Different number of sets per side',
                        ),
                        _setsDiffer,
                        _setSetsDiffer,
                        subtitle: tr(
                          'Np. prawa 3 i lewa 2. Dodatkowe serie idą na '
                              'końcu.',
                          'E.g. right 3 and left 2. The extra sets go last.',
                        ),
                      ),
                  ],
                ),
                if (_isMain && _tracksWeight)
                  _field(
                    _weightStep,
                    tr('Skok ciężaru (kg)', 'Weight step (kg)'),
                    helper: _weightStepNote,
                    check: _parseWeightStep,
                    number: true,
                  ),
                if (_isMain && _hasProgression) _progressionChoice(context),
                if (_isMain && _perSide) ...[
                  _field(
                    _sideRest,
                    tr(
                      'Przerwa między stronami (opcjonalnie)',
                      'Rest between sides (optional)',
                    ),
                    hint: tr('np. 1 min', 'e.g. 1 min'),
                    helper: tr(
                      'Po drugiej stronie obowiązuje zwykła przerwa',
                      'After the second side the normal rest applies',
                    ),
                    check: _optional(parseRest),
                  ),
                  _startSideChoice(context),
                ],
                if (_hasRampUp) ...[
                  RampUpRows(
                    sets: _rampUp,
                    onChanged: _setRampUp,
                    usesBodyweight: _usesBodyweight,
                  ),
                  if (_rampUp.isNotEmpty)
                    _field(
                      _bar,
                      tr('Ciężar sztangi (kg)', 'Bar weight (kg)'),
                      helper: tr(
                        'Zostaw puste, gdy ćwiczenie jest bez sztangi',
                        'Leave empty if the exercise has no bar',
                      ),
                      check: _checkBar,
                      number: true,
                    ),
                ],
                // W części głównej superserię tworzy się na liście ćwiczeń.
                if (!_isMain)
                  _field(
                    _group,
                    tr('Blok (opcjonalnie)', 'Block (optional)'),
                    hint: tr(
                      'np. Dynamic Stretching',
                      'e.g. Dynamic Stretching',
                    ),
                  ),
                _field(
                  _notes,
                  tr(
                    'Opis i uwagi (opcjonalnie)',
                    'Description and notes (optional)',
                  ),
                  helper: tr(
                    'Każda uwaga od myślnika. Tekst z PDF możesz wkleić '
                        'bez poprawiania złamanych wierszy.',
                    'Start each note with a dash. You can paste text from a '
                        'PDF without fixing broken lines.',
                  ),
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
                    child: _buttonLabel(
                      tr(
                        'Zapisz i dodaj drugie ćwiczenie',
                        'Save and add the second exercise',
                      ),
                    ),
                  ),
                )
              else ...[
                if (_isNew)
                  Expanded(
                    flex: 3,
                    child: FilledButton.tonal(
                      onPressed: () => _save(addAnother: true),
                      style: _buttonStyle,
                      child: _buttonLabel(
                        tr('Zapisz i dodaj następne', 'Save and add another'),
                      ),
                    ),
                  ),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () => _save(addAnother: false),
                    style: _buttonStyle,
                    child: _buttonLabel(
                      widget.block == null
                          ? tr('Zapisz', 'Save')
                          : tr('Zapisz i zakończ', 'Save and finish'),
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

  /// Zmiany w kolejnych tygodniach bloku, z numerami tygodni całego planu.
  Widget _changesCard(BlockWeeks weeks) => Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: const EdgeInsets.only(left: 18, right: 12),
          title: Text(
            tr('Zmiany w kolejnych tygodniach', 'Changes in later weeks'),
          ),
          subtitle: TileDescription(
            tr(
              'Np. od tygodnia 3 więcej serii albo mniejszy RIR. Obowiązują do '
                  'końca bloku albo do następnej zmiany.',
              'E.g. more sets or a lower RIR from week 3. They apply until the '
                  'end of the block or the next change.',
            ),
          ),
        ),
        for (final (index, change) in _changes.indexed)
          ListTile(
            contentPadding: const EdgeInsets.only(left: 18, right: 4),
            title: Text(_changeTitle(weeks, change)),
            subtitle: TileDescription(change.describe(measure: _measure)),
            onTap: () => _editChange(weeks, index: index),
            trailing: IconButton(
              tooltip: tr('Usuń zmianę', 'Delete the change'),
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () =>
                  setState(() => _changes = _changes.without(index)),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _editChange(weeks),
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('Dodaj zmianę', 'Add a change')),
            ),
          ),
        ),
      ],
    ),
  );

  /// Tydzień zmiany w numeracji planu. Po skróceniu bloku zmiana może być
  /// już za jego końcem.
  static String _changeTitle(BlockWeeks weeks, WeekChange change) {
    final week = weeks.first + change.fromWeek - 1;
    return change.fromWeek > weeks.count
        ? tr(
            'Od tygodnia $week (po końcu bloku)',
            'From week $week (after the block ends)',
          )
        : tr('Od tygodnia $week', 'From week $week');
  }

  /// Strona, od której zaczyna się każdą serię, np. słabsza.
  Widget _progressionChoice(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            tr('Asystent progresji', 'Progression assistant'),
            style: theme.textTheme.bodyMedium,
          ),
        ),
        SegmentedPills(
          labels: ['Auto', tr('Podwójna', 'Double'), tr('Do RIR', 'To RIR')],
          selected: _progression.index,
          onSelected: (index) =>
              setState(() => _progression = ProgressionMode.values[index]),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            switch (_progression) {
              ProgressionMode.auto => tr(
                'Przy zakresie, np. 8–12: najpierw powtórzenia, potem ciężar. '
                    'Przy np. 5 z RIR: ciężar z szacunku 1RM.',
                'For a range, e.g. 8–12: reps first, then weight. For e.g. '
                    '5 with RIR: weight from your estimated 1RM.',
              ),
              ProgressionMode.doubleProgression => tr(
                'Najpierw powtórzenia do górnej granicy zakresu, potem '
                    'ciężar.',
                'Reps first, up to the top of the range, then weight.',
              ),
              ProgressionMode.loadToReserve => tr(
                'Ciężar z szacunku 1RM na górną granicę zakresu przy RIR '
                    'z planu.',
                'Weight from your estimated 1RM for the top of the range '
                    'at the planned RIR.',
              ),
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
          child: Text(
            tr('Zaczynaj od strony', 'Start with'),
            style: theme.textTheme.bodyMedium,
          ),
        ),
        SegmentedPills(
          labels: [
            tr('Dowolnej', 'Either side'),
            tr('Lewej', 'Left'),
            tr('Prawej', 'Right'),
          ],
          selected: choices.indexOf(_startSide),
          onSelected: (index) => setState(() => _startSide = choices[index]),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            tr(
              'Np. od słabszej, gdy strony się różnią',
              'E.g. with the weaker side if they differ',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  /// Liczba serii ćwiczenia albo jednej strony.
  Widget _setsField(Side? side) => _field(
    side == null ? _sets : _sideFields[side.index],
    _setsLabel(side),
    check: side == null ? _checkSets : _checkSideSets,
    number: true,
  );

  /// Serie z celem: powtórzeniami, czasem, długościami albo polami techniki.
  List<Widget> _goalFields() {
    if (_pyramid case final pyramid?) {
      return [
        PyramidRows(
          draft: pyramid,
          onChanged: (draft) => setState(() => _pyramid = draft),
        ),
      ];
    }
    final goal = switch (_special) {
      final special? => [
        for (final (index, field) in special.fields.indexed)
          _field(
            _technique[index],
            field.label,
            hint: field.hint,
            number: field.isNumber,
            check: (text) => special.checkField(index, text),
          ),
      ],
      null => [_amountField()],
    };
    final fields = [
      if (_hasSetsField && !_hasSideSets) _setsField(null),
      ...goal,
    ];
    return [
      if (_hasSideSets) _pair(_setsField(Side.left), _setsField(Side.right)),
      // Parami, a ostatnie bez pary na całą szerokość.
      for (var index = 0; index < fields.length; index += 2)
        if (index + 1 < fields.length)
          _pair(fields[index], fields[index + 1])
        else
          fields[index],
    ];
  }

  /// Kiedy aplikacja podbije ciężar o skok. AMRAP na czas nie ma górnej
  /// granicy, więc w nim skok to tylko krok przycisków.
  String get _weightStepNote => switch (_special) {
    null || SpecialKind.topSet || SpecialKind.pyramid => tr(
      'O tyle aplikacja podbije ciężar, gdy zrobisz górę zakresu, '
          'np. 1,25 w podciąganiu',
      'The app adds this much when you hit the top of the range, '
          'e.g. 1.25 for pull-ups',
    ),
    SpecialKind.repTotal => tr(
      'O tyle aplikacja podbije ciężar, gdy zmieścisz się w limicie serii, '
          'np. 1,25 w podciąganiu',
      'The app adds this much when you fit within the set limit, '
          'e.g. 1.25 for pull-ups',
    ),
    SpecialKind.timedAmrap => tr(
      'Tyle dodaje i odejmuje przycisk przy ciężarze',
      'The buttons next to the weight add and subtract this much',
    ),
    _ => tr(
      'O tyle aplikacja podbije ciężar, gdy wszystkie serie wyjdą '
          'w całości, np. 1,25 w podciąganiu',
      'The app adds this much when you complete every set in full, '
          'e.g. 1.25 for pull-ups',
    ),
  };

  Widget _restField() => _field(
    _rest,
    tr('Przerwa', 'Rest'),
    hint: tr('np. 3 min', 'e.g. 3 min'),
    check: _optional(parseRest),
  );

  Widget _tempoField() => _field(
    _pace,
    'Tempo',
    hint: tr('np. 20x1', 'e.g. 20x1'),
    check: _optional(Tempo.parse),
  );

  Widget _amountField() => _field(
    _amount,
    _kind.amountLabel,
    hint: _kind.amountHint,
    check: _kind == _Kind.timed ? parseDuration : IntRange.parse,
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
  }) => PlanField(
    fieldKey: _keyOf(controller),
    controller: controller,
    label: label,
    hint: hint,
    helper: helper,
    check: check,
    number: number,
    lines: lines,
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
    final sets = parseCount(text);
    if (_isMain) _checkPartners(sets);
    return sets;
  }

  /// Serie jednej strony. Z superserią porównuje się tę, która ma ich więcej,
  /// bo to ona decyduje o liczbie serii ćwiczenia.
  int _checkSideSets(String text) {
    final sets = parseCount(text);
    if (sets == _plannedSets) _checkPartners(sets);
    return sets;
  }

  void _checkPartners(int sets) {
    for (final partner in widget.partners) {
      if ((sets - partner.sets).abs() > 1) {
        throw ValidationException(
          tr(
            'W superserii liczba serii może się różnić najwyżej o 1, '
                'a „${partner.name}” ma ${partner.sets}.',
            'In a superset the number of sets may differ by at most 1, '
                'and “${partner.name}” has ${partner.sets}.',
          ),
        );
      }
    }
  }

  static double? _parseBar(String text) {
    if (text.trim().isEmpty) return null;
    return parseNumber(text) ??
        (throw ValidationException(
          tr('Ciężar sztangi: wpisz liczbę.', 'Bar weight: enter a number.'),
        ));
  }

  static double _parseWeightStep(String text) {
    final step = parseNumber(text);
    if (step == null || step <= 0 || step > 50) {
      throw ValidationException(
        tr(
          'Skok ciężaru: wpisz od 0 do 50 kg.',
          'Weight step: enter 0 to 50 kg.',
        ),
      );
    }
    return step;
  }

  String get _reserveHint => switch (_special) {
    // Dwie liczby: ciężkie i lżejsze serie.
    SpecialKind.topSet => tr('np. 1-3', 'e.g. 1-3'),
    // Liczba serii zależy od ćwiczącego, więc zwykle wystarcza jedna.
    SpecialKind.repTotal => tr('np. 2', 'e.g. 2'),
    _ when _hasPlainSets => tr('np. 2-2-A', 'e.g. 2-2-A'),
    _ => tr('np. 2-2-1', 'e.g. 2-2-1'),
  };

  void _checkReserve(String text) {
    final reserve = parseReservePlan(text);
    if (reserve.amrap.isNotEmpty && !_hasPlainSets) {
      throw ValidationException(
        tr(
          'AMRAP (A) tylko w zwykłych ćwiczeniach na powtórzenia.',
          'AMRAP (A) only works in regular rep-based exercises.',
        ),
      );
    }
    final count = reserve.targets.length;
    final sets = _plannedSets;
    // Dwie liczby przy ciężkich i lżejszych seriach rozpisze [spreadReserve].
    if (count == 2 && _special == SpecialKind.topSet) return;
    if (count > 1 && sets != null && count != sets) {
      throw ValidationException(
        tr(
          'Podaj 1 wartość albo $sets, po jednej na serię.',
          'Enter 1 value or $sets, one for each set.',
        ),
      );
    }
  }

  /// Błędy serii stoją przy ich komórkach, więc tu liczy się sama sztanga.
  void _checkBar(String text) {
    final bar = _parseBar(text);
    try {
      RampSetDraft.readAll(_rampUp, barKg: bar);
    } on CellException {
      return;
    }
  }
}

/// Zasady techniki specjalistycznej nad jej polami.
class _TechniqueRules extends StatelessWidget {
  const _TechniqueRules(this.rules);

  final String rules;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        rules,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
