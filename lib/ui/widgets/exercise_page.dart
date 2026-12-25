import 'package:material_ui/material_ui.dart';

import '../../domain/app_settings.dart';
import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/exercise_blocks.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/progress.dart';
import '../../domain/set_correction.dart';
import '../../domain/set_pattern/set_pattern.dart';
import '../../domain/set_result.dart';
import '../../domain/split_set_result.dart';
import '../../domain/technique/technique.dart';
import '../../domain/workout.dart';
import '../../domain/workout_session.dart';
import '../formatting.dart';
import '../set_parts_controller.dart';
import '../settings_controller.dart';
import '../theme.dart';
import 'clocked_set_view.dart';
import 'countdown_dial.dart';
import 'grouped_card.dart';
import 'pyramid_card.dart';
import 'pyramid_shape.dart';
import 'segmented_pills.dart';
import 'set_editor.dart';
import 'set_parts_view.dart';
import 'split_set_form.dart';
import 'ramp_up_card.dart';
import 'rep_total_bar.dart';
import 'set_form.dart';
import 'target_weight_field.dart';
import 'tile_description.dart';

/// Propozycja na serię [nextSetIndex] po dzisiejszych wynikach [today].
typedef CorrectionFor = SetCorrection? Function(
  List<SetResult> today,
  int nextSetIndex,
);

/// Strona jednego ćwiczenia w trakcie treningu.
class ExercisePage extends StatefulWidget {
  const ExercisePage({
    super.key,
    required this.session,
    required this.stepIndex,
    required this.onChanged,
    required this.onSetSaved,
    this.previous,
    this.onChangeBodyWeight,
    this.correctionFor,
  });

  final WorkoutSession session;
  final int stepIndex;

  /// Wynik tego ćwiczenia z wcześniejszego treningu; `null`, gdy go nie ma.
  final PreviousPerformance? previous;

  /// Otwiera okno masy ciała; widoczne w ćwiczeniu z masą ciała.
  final VoidCallback? onChangeBodyWeight;

  /// Wywoływane po każdej zmianie w [session], żeby ekran się odświeżył.
  final VoidCallback onChanged;

  /// Wywoływane po zapisaniu serii albo jednej strony: zaczyna się przerwa.
  final ValueChanged<SetResult> onSetSaved;

  /// Korekta następnej serii; `null`, gdy asystent jest wyłączony.
  final CorrectionFor? correctionFor;

  @override
  State<ExercisePage> createState() => _ExercisePageState();
}

class _ExercisePageState extends State<ExercisePage>
    with AutomaticKeepAliveClientMixin {
  /// Przesunięcie do innego ćwiczenia nie może przerwać odliczania planku ani
  /// skasować liczb wpisanych w formularz.
  @override
  bool get wantKeepAlive => true;

  /// Formularz bieżącej serii. Nowa seria dostaje nowy klucz, a z nim pusty
  /// formularz.
  var _form = GlobalKey<SetEditorState>();
  Object? _formId;

  GlobalKey<SetEditorState> _formFor(Object id) {
    if (_formId != id) {
      _formId = id;
      _form = GlobalKey();
    }
    return _form;
  }

  /// Przebieg bieżącej serii klastra albo rest-pause i liczba wyników, przy
  /// której powstał: następna seria zaczyna się od nowa.
  ({int results, SetPartsController controller})? _run;

  SetPartsController? get _parts {
    final exercise = _step.exercise;
    if (!_canLogSet || exercise is! SpecialExercise) return null;
    final technique = exercise.technique;
    if (technique is! PausedTechnique) return null;
    if (_run?.results != _results.length) {
      _run?.controller.dispose();
      _run = (results: _results.length, controller: _startParts(technique));
    }
    return _run!.controller;
  }

  /// Krąg i przyciski odświeżają się same, co ułamek sekundy. Cała strona
  /// dopiero wtedy, gdy zmieni się część albo wejdzie „Zapisz serię”.
  SetPartsController _startParts(PausedTechnique technique) {
    final controller = SetPartsController(technique);
    ({int done, bool isFinished}) state() =>
        (done: controller.done, isFinished: controller.isFinished);
    var last = state();
    return controller..addListener(() {
      if (state() == last) return;
      last = state();
      if (last.isFinished) _form.currentState?.keepParts(last.done);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _run?.controller.dispose();
    super.dispose();
  }

  /// Strona wybrana przez użytkownika na początek serii.
  Side? _chosenStart;

  /// Liczba wyników, przy której użytkownik przyjął albo odrzucił korektę;
  /// po następnej serii pojawia się nowa.
  int? _correctionHandledAt;

  WorkoutSession get _session => widget.session;
  int get _index => widget.stepIndex;

  /// Strona, której dotyczy formularz: brakująca w bieżącej serii, jedyna
  /// z pozostałymi seriami, z planu, wybrana albo ta sama co w poprzedniej
  /// serii.
  Side? get _side {
    if (!_step.exercise.perSide) return null;
    return _session.pendingSide(_index) ??
        _soloSide ??
        _step.exercise.startSide ??
        _chosenStart ??
        _session.startSideFor(_index) ??
        Side.left;
  }

  /// Strona, która bieżącą serię robi sama.
  Side? get _soloSide => _session.soloSide(_index);

  /// Czy użytkownik może wybrać, od której strony zaczyna serię.
  bool get _choosesSide =>
      _step.exercise.perSide &&
      _step.exercise.startSide == null &&
      _soloSide == null &&
      _session.pendingSide(_index) == null;
  WorkoutStep get _step => _session.workout.steps[_index];
  List<SetResult> get _results => _session.resultsFor(_index);

  /// Ćwiczenie z piramidą; `null` w każdym innym.
  StrengthExercise? get _pyramid => switch (_step.exercise) {
    StrengthExercise(pattern: Pyramid()) && final exercise => exercise,
    _ => null,
  };

  bool get _canLogSet =>
      _step.recordsResults && !_session.isStepComplete(_index);

  void _saveSet(SetResult result) {
    _session.logSet(_index, result);
    widget.onSetSaved(result);
  }

  void _undoSet() {
    _session.undoLastSet(_index);
    // Poprawiona seria może dać inną korektę niż ta już przyjęta.
    _correctionHandledAt = null;
    // Zrobionej serii się nie powtarza, tylko poprawia jej liczby.
    _parts?.stop();
    widget.onChanged();
  }

  void _setTargetWeight(double? kilograms) {
    _session.setTargetWeight(_index, kilograms);
    widget.onChanged();
  }

  /// Zapamiętuje czas na przygotowanie dla ćwiczenia o tej nazwie.
  Future<void> _changePreparation(Duration preparation) async {
    final settings = SettingsScope.maybeOf(context);
    if (settings == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await settings.change(
        settings.current.withPreparationFor(_step.exercise.name, preparation),
      );
    } on AppException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  void _toggleRampSet(int setIndex) {
    _session.toggleRampSet(_index, setIndex);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final exercise = _step.exercise;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          // Zwykła kolumna zamiast listy: lista usuwa to, czego nie widać,
          // więc przycisk zapisu nie znalazłby formularza.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              screenPadding,
              12,
              screenPadding,
              16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                _Heading(_step, _session.workout.blockAt(_index), _index),
                if (_clock(context, exercise) case final clock?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: clock,
                  ),
                if (_step.recordsResults) ..._sets(context, exercise),
              ],
            ),
          ),
        ),
        if (_canLogSet) _actions(exercise),
      ],
    );
  }

  /// Zegar serii: odliczanie całej, rundy albo krótkie przerwy; `null`, gdy
  /// serii nic nie odmierza.
  Widget? _clock(BuildContext context, Exercise exercise) {
    if (_parts case final parts?) {
      return parts.isFinished ? null : SetPartsView(parts);
    }
    final preparation =
        SettingsScope.maybeOf(context)?.current.preparationFor(exercise.name) ??
        AppSettings.defaultPreparation;
    if (exercise case SpecialExercise(:final ClockedTechnique technique)) {
      return ClockedSetView(
        // Zapisana seria zatrzymuje zegar, a następna zaczyna od nowa.
        key: ValueKey(_results.length),
        technique: technique,
        preparation: preparation,
        onPreparationChanged: _changePreparation,
        onStopped: (done) => _form.currentState?.keepParts(done),
      );
    }
    return switch (exercise.countdown) {
      final duration? => CountdownDial(
        key: exercise is SpecialExercise ? ValueKey(_results.length) : null,
        duration: duration,
        preparation: preparation,
        onPreparationChanged: _changePreparation,
        // W AMRAP-ie warto wiedzieć, że czas się kończy.
        signalsEnding: exercise is SpecialExercise,
      ),
      null => null,
    };
  }

  List<Widget> _sets(BuildContext context, Exercise exercise) {
    final side = _side;
    // Druga strona zaczyna od wyniku pierwszej.
    final firstSide = _session.pendingSide(_index) == null
        ? null
        : _results.last;
    final setsDone = _session.setsDoneIn(_index);
    final targetWeight = _session.targetWeightFor(_index);
    // Ciężar, który wynika z innych serii, np. lżejszych po najcięższej.
    final derivedWeight = exercise.loadAfter(
      _results,
      setsDone,
      targetKg: targetWeight,
      side: side,
      bodyWeightKg: _session.bodyWeightKg ?? 0,
    );
    final suggestedWeight =
        derivedWeight ??
        firstSide?.weightKg ??
        suggestWeight(
          today: _results,
          setIndex: setsDone,
          previous: widget.previous,
          side: side,
          targetWeightKg: targetWeight,
        );
    final pyramid = _pyramid;
    return [
      // Po pierwszej serii roboczej karta tylko zajmowałaby miejsce, tak jak
      // w trakcie klastra.
      if (exercise.rampUp case final rampUp?
          when _results.isEmpty && (_parts?.done ?? 0) == 0)
        RampUpCard(
          rampUp: rampUp,
          perSide: exercise.perSide,
          targetWeight: targetWeight,
          isDone: (index) => _session.isRampSetDone(_index, index),
          onTargetChanged: _setTargetWeight,
          onToggle: _toggleRampSet,
          usesBodyweight: exercise.usesBodyweight,
          bodyWeightKg: _session.bodyWeightKg,
          stepKg: exercise.weightStepKg,
        ),
      // Później ciężar top setu zmienia się w jego wierszu na karcie piramidy.
      if (pyramid != null && _results.isEmpty && pyramid.setsBeforeTop > 0)
        _TopWeightCard(
          exercise: pyramid,
          value: targetWeight,
          onChanged: _setTargetWeight,
          previous: widget.previous,
        ),
      if (_canLogSet) ...[
        _setHeading(context, exercise, setsDone, side, derivedWeight),
        if (_choosesSide && side != null)
          SegmentedPills(
            labels: [
              tr('Lewa strona', 'Left side'),
              tr('Prawa strona', 'Right side'),
            ],
            selected: side.index,
            onSelected: (index) =>
                setState(() => _chosenStart = Side.values[index]),
          ),
        if (exercise.usesBodyweight)
          if (_session.bodyWeightKg case final body?)
            _BodyWeightRow(body, onChange: widget.onChangeBodyWeight),
        if (firstSide == null && _correctionHandledAt != _results.length)
          if (widget.correctionFor?.call(_results, setsDone)
              case final correction?)
            _CorrectionCard(
              correction,
              onAccept: () {
                _form.currentState?.fill(
                  weightKg: correction.weightKg,
                  reps: correction.reps,
                );
                setState(() => _correctionHandledAt = _results.length);
              },
              onDismiss: () =>
                  setState(() => _correctionHandledAt = _results.length),
            ),
        _setForm(exercise, setsDone, side, firstSide, suggestedWeight),
      ],
      if (pyramid != null)
        PyramidCard(
          exercise: pyramid,
          results: _results,
          side: side,
          targetWeight: targetWeight,
          onTargetChanged: _results.isEmpty ? null : _setTargetWeight,
          bodyWeightKg: _session.bodyWeightKg ?? 0,
          onUndo: _undoSet,
        )
      else if (_results.isNotEmpty)
        GroupedCard(
          children: [
            for (final (index, result) in _results.indexed)
              _SavedSet(
                number: _results.setOf(index) + 1,
                result: result,
                onUndo: index == _results.length - 1 ? _undoSet : null,
              ),
          ],
        ),
    ];
  }

  /// Która to seria, co w niej zrobić i jak wyszła poprzednio.
  Widget _setHeading(
    BuildContext context,
    Exercise exercise,
    int setsDone,
    Side? side,
    double? derivedWeight,
  ) {
    final theme = Theme.of(context);
    final pyramid = _pyramid;
    final title = Text(
      [
        exercise.describeNextSet(_results, side: side),
        if (side != null && !_choosesSide)
          tr('${side.label} strona', '${side.label} side'),
        if (exercise.setLabel(setsDone) case final label?) noBreak(label),
      ].join(' · '),
      style: theme.textTheme.titleLarge,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          if (pyramid == null)
            title
          else ...[
            Row(
              spacing: 12,
              children: [
                Expanded(child: title),
                SizedBox(
                  width: 84,
                  child: PyramidShape(
                    [
                      for (var set = 0; set < pyramid.sets; set++)
                        pyramid.shareFor(set),
                    ],
                    topIndex: pyramid.setsBeforeTop,
                    current: setsDone,
                    height: 28,
                  ),
                ),
              ],
            ),
            Text(_goalOf(pyramid, setsDone), style: theme.textTheme.bodyLarge),
          ],
          if (exercise is RepTotalExercise)
            ..._totalLines(theme, exercise, side),
          if (widget.previous case final previous?)
            ..._previousLines(context, previous, setsDone, side),
          if (derivedWeight != null && pyramid == null)
            if (exercise.derivedLoadNote(setsDone, derivedWeight)
                case final note?)
              Text(note, style: _accentStyle(context)),
        ],
      ),
    );
  }

  /// Cel serii piramidy, np. „6–8 powt. · 90% top setu · RIR 2”.
  static String _goalOf(StrengthExercise exercise, int set) => [
    exercise.targetFor(set),
    if (exercise.placeOf(set) != SetPlace.top)
      tr(
        '${formatPercent(exercise.shareFor(set))}% top setu',
        '${formatPercent(exercise.shareFor(set))}% of the top set',
      ),
    if (exercise.isAmrapSet(set))
      tr('do upadku', 'to failure')
    else if (exercise.reserveForSet(set) case final reserve?)
      'RIR $reserve',
  ].map(noBreak).join(' · ');

  /// Pasek sumy powtórzeń i informacja, że limit serii już minął.
  List<Widget> _totalLines(
    ThemeData theme,
    RepTotalExercise exercise,
    Side? side,
  ) => [
    RepTotalBar(
      done: [
        for (final result in _results)
          if (result.side == side) result.value,
      ],
      total: exercise.total,
    ),
    if (exercise.setsIn(_results) >= exercise.sets)
      Text(
        tr(
          'Limit ${exercise.sets} serii już minął, więc następnym razem '
              'ciężar zostaje',
          'The limit of ${exercise.sets} sets has passed, so the weight stays '
              'the same next time',
        ),
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
  ];

  /// Formularz serii. Każdy zapisany wynik daje nowy, a pierwsza seria
  /// odświeża się także po zmianie ciężaru docelowego.
  Widget _setForm(
    Exercise exercise,
    int setIndex,
    Side? side,
    SetResult? firstSide,
    double? suggestedWeight,
  ) {
    if (exercise is SpecialExercise &&
        exercise.technique.plannedParts.isNotEmpty) {
      return SplitSetForm.of(
        exercise,
        key: _formFor((_results.length, suggestedWeight)),
        setIndex: setIndex,
        side: side,
        suggestedWeight: suggestedWeight,
        suggestedParts: firstSide is SplitSetResult ? firstSide.parts : null,
        bodyWeightKg: _session.bodyWeightKg ?? 0,
        onSave: _saveSet,
      );
    }
    // W AMRAP-ie na czas i przy sumie powtórzeń plan nie mówi, ile zrobić
    // w serii, więc zaczyna się od poprzedniego razu. Historia wczytuje się
    // chwilę po otwarciu ekranu, dlatego ta podpowiedź jest też częścią
    // klucza.
    final attempt = switch (widget.previous) {
      final previous? when previous.isComparable =>
        previous.resultFor(setIndex, side: side)?.value,
      _ => null,
    };
    final suggestedValue = switch (exercise) {
      RepTotalExercise() => exercise.suggestNext(
        _results,
        side: side,
        previous: firstSide?.value ?? attempt,
      ),
      SpecialExercise() => firstSide?.value ?? attempt,
      _ => firstSide?.value,
    };
    return SetForm(
      key: _formFor((_results.length, suggestedWeight, suggestedValue)),
      exercise: exercise,
      setIndex: setIndex,
      side: side,
      suggestedValue: suggestedValue,
      suggestedWeight: suggestedWeight,
      onSave: _saveSet,
    );
  }

  static TextStyle? _accentStyle(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.secondary,
      fontWeight: FontWeight.w600,
    );
  }

  /// Wynik tej samej serii z poprzedniego razu i podpowiedź na dziś.
  List<Widget> _previousLines(
    BuildContext context,
    PreviousPerformance previous,
    int setIndex,
    Side? side,
  ) {
    final result = previous.resultFor(setIndex, side: side);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final accent = _accentStyle(context);
    final planned = previous.log.exercise;
    final label = previous.advice?.isAfterBreak ?? false
        ? tr('Przed przerwą', 'Before the break')
        : previous.isComparable
        ? tr('Poprzednio', 'Last time')
        : planned == null
        ? tr('Ostatnio', 'Most recent')
        : tr(
            'Ostatnio przy ${planned.headline}',
            'Most recent at ${planned.headline}',
          );
    // O lżejszej serii decyduje dzisiejsza najcięższa, a nie poprzedni raz.
    final leads = _step.exercise.leadsProgress(setIndex);
    final advice = leads ? previous.advice : null;
    final repTarget = result == null ? null : advice?.repTarget(result.value);
    return [
      if (result != null)
        Text(
          keepUnits(
            '$label (${formatShortDate(previous.date)}): ${result.summary}',
          ),
          style: muted,
        ),
      if (advice?.note case final note?)
        Text(note, style: accent)
      else if (previous.weightIncreaseKg case final step? when leads)
        Text(WeightAdvice.increaseNote(step, _step.exercise), style: accent),
      if (repTarget != null)
        Text(
          tr(
            'Ten sam ciężar, cel: $repTarget powt.',
            'Same weight, target: ${formatReps(repTarget)}',
          ),
          style: advice?.note == null ? accent : muted,
        ),
    ];
  }

  Widget _actions(Exercise exercise) => Padding(
    padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_parts case final parts? when !parts.isFinished)
          SetPartsActions(parts)
        else ...[
          FilledButton(
            onPressed: () => _form.currentState?.save(),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
            child: Text(switch (_side) {
              final side? => tr(
                'Zapisz ${side.accusative} stronę',
                'Save ${side.accusative} side',
              ),
              null => tr('Zapisz serię', 'Save set'),
            }),
          ),
          if (_parts case final parts?)
            TextButton(
              onPressed: parts.undo,
              child: Text(tr('Wróć do zegara', 'Back to the timer')),
            ),
        ],
      ],
    ),
  );
}

/// Planowany ciężar top setu na początku piramidy, z powodem podpowiedzi.
class _TopWeightCard extends StatelessWidget {
  const _TopWeightCard({
    required this.exercise,
    required this.value,
    required this.onChanged,
    required this.previous,
  });

  final StrengthExercise exercise;
  final double? value;
  final void Function(double? kilograms) onChanged;
  final PreviousPerformance? previous;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final note =
        previous?.advice?.note ??
        switch (previous?.weightIncreaseKg) {
          final step? => WeightAdvice.increaseNote(step, exercise),
          null => null,
        };
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            TargetWeightField(
              label: exercise.usesBodyweight
                  ? tr('Obciążenie top setu', 'Top set added weight')
                  : tr('Ciężar top setu', 'Top set weight'),
              value: value,
              onChanged: onChanged,
              step: exercise.weightStepKg,
              startValue: exercise.usesBodyweight ? 0 : 20,
            ),
            Text(
              note ??
                  tr(
                    'Z niego liczą się pozostałe serie.',
                    'The other sets are worked out from it.',
                  ),
              style: note == null
                  ? theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    )
                  : _ExercisePageState._accentStyle(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Masa ciała z dnia treningu, którą można poprawić.
class _BodyWeightRow extends StatelessWidget {
  const _BodyWeightRow(this.kilograms, {required this.onChange});

  final double kilograms;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            tr(
              'Masa ciała: ${formatWeight(kilograms)} kg',
              'Body weight: ${formatWeight(kilograms)} kg',
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const Spacer(),
        if (onChange != null)
          TextButton(onPressed: onChange, child: Text(tr('Zmień', 'Change'))),
      ],
    );
  }
}

/// Zapisana seria; ostatnią można cofnąć i poprawić.
class _SavedSet extends StatelessWidget {
  const _SavedSet({required this.number, required this.result, this.onUndo});

  final int number;
  final SetResult result;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      minTileHeight: 60,
      leading: Icon(Icons.check_circle_rounded, color: colors.secondary),
      title: Text(result.summary),
      subtitle: TileDescription(switch (result.side) {
        final side? => tr(
          'Seria $number · ${side.label} strona',
          'Set $number · ${side.label} side',
        ),
        null => tr('Seria $number', 'Set $number'),
      }),
      trailing: onUndo == null
          ? null
          : IconButton(
              onPressed: onUndo,
              tooltip: tr('Cofnij serię', 'Undo set'),
              icon: const Icon(Icons.undo_rounded),
            ),
    );
  }
}

/// Nazwa ćwiczenia i parametry z planu.
class _Heading extends StatelessWidget {
  const _Heading(this.step, this.block, this.stepIndex);

  final WorkoutStep step;
  final BlockRange block;
  final int stepIndex;

  /// Superseria i technika nad nazwą, np. „Shoulder Superset · 1 z 2”.
  List<String> get _labels => [
    if (step.exercise.group case final group?) _describeBlock(group),
    ?step.exercise.techniqueName,
  ];

  /// Np. „Shoulder Superset · 1 z 2”.
  String _describeBlock(String name) {
    final size = block.end - block.start;
    return size == 1
        ? name
        : tr(
            '$name · ${stepIndex - block.start + 1} z $size',
            '$name · ${stepIndex - block.start + 1} of $size',
          );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exercise = step.exercise;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          for (final label in _labels)
            Text(
              label,
              style: theme.textTheme.titleSmall?.copyWith(
                color: phaseColor(theme.colorScheme, step.phase),
              ),
            ),
          Text(exercise.name, style: theme.textTheme.headlineMedium),
          Text(
            describeTargets(exercise),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Parametry w jednym wierszu, np. „3 × 12–15 powt. · RIR 1-1-0 · tempo 31x1”.
String describeTargets(Exercise exercise) => [
  keepUnits(exercise.headline),
  if (exercise.reserveText.isNotEmpty)
    noBreak('${exercise.measure.reserveLabel} ${exercise.reserveText}'),
  if (exercise.manner case final manner?)
    exercise.measure == Measure.reps ? noBreak(manner) : manner,
].join(' · ');

/// Propozycja na następną serię po serii wyraźnie lżejszej albo cięższej
/// niż w planie. Nic nie wpisuje sama: dopiero przycisk wypełnia formularz.
class _CorrectionCard extends StatelessWidget {
  const _CorrectionCard(
    this.correction, {
    required this.onAccept,
    required this.onDismiss,
  });

  final SetCorrection correction;
  final VoidCallback onAccept;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 4, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                Icon(Icons.tune_rounded, size: 20, color: colors.secondary),
                Expanded(
                  child: Text(
                    correction.reason,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onDismiss,
                  tooltip: tr('Bez zmian', 'No change'),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.close_rounded,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.tonal(
                onPressed: onAccept,
                child: Text(correction.label),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
