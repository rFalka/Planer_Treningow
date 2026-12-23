import 'package:material_ui/material_ui.dart';

import '../../domain/app_settings.dart';
import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/exercise_blocks.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/progress.dart';
import '../../domain/set_correction.dart';
import '../../domain/set_result.dart';
import '../../domain/workout.dart';
import '../../domain/workout_session.dart';
import '../formatting.dart';
import '../settings_controller.dart';
import '../theme.dart';
import 'countdown_dial.dart';
import 'grouped_card.dart';
import 'segmented_pills.dart';
import 'ramp_up_card.dart';
import 'set_form.dart';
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
  var _form = GlobalKey<SetFormState>();
  Object? _formId;

  GlobalKey<SetFormState> _formFor(Object id) {
    if (_formId != id) {
      _formId = id;
      _form = GlobalKey();
    }
    return _form;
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
  Side? get _soloSide => _step.exercise.soloSideIn(_session.setsDoneIn(_index));

  /// Czy użytkownik może wybrać, od której strony zaczyna serię.
  bool get _choosesSide =>
      _step.exercise.perSide &&
      _step.exercise.startSide == null &&
      _soloSide == null &&
      _session.pendingSide(_index) == null;
  WorkoutStep get _step => _session.workout.steps[_index];
  List<SetResult> get _results => _session.resultsFor(_index);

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
                if (exercise.countdown case final duration?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: CountdownDial(
                      duration: duration,
                      preparation:
                          SettingsScope.maybeOf(context)?.current
                              .preparationFor(exercise.name) ??
                          AppSettings.defaultPreparation,
                      onPreparationChanged: _changePreparation,
                    ),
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

  List<Widget> _sets(BuildContext context, Exercise exercise) {
    final side = _side;
    // Druga strona zaczyna od wyniku pierwszej.
    final firstSide = _session.pendingSide(_index) == null
        ? null
        : _results.last;
    final setsDone = _session.setsDoneIn(_index);
    final suggestedWeight =
        firstSide?.weightKg ??
        suggestWeight(
          today: _results,
          setIndex: setsDone,
          previous: widget.previous,
          side: side,
          targetWeightKg: _session.targetWeightFor(_index),
        );
    final styles = Theme.of(context).textTheme;
    return [
      // Po pierwszej serii roboczej karta tylko zajmowałaby miejsce.
      if (exercise.rampUp case final rampUp? when _results.isEmpty)
        RampUpCard(
          rampUp: rampUp,
          perSide: exercise.perSide,
          targetWeight: _session.targetWeightFor(_index),
          isDone: (index) => _session.isRampSetDone(_index, index),
          onTargetChanged: _setTargetWeight,
          onToggle: _toggleRampSet,
          usesBodyweight: exercise.usesBodyweight,
          bodyWeightKg: _session.bodyWeightKg,
          stepKg: exercise.weightStepKg,
        ),
      if (_canLogSet) ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                [
                  tr(
                    'Seria ${setsDone + 1} z ${exercise.setsOn(side)}',
                    'Set ${setsDone + 1} of ${exercise.setsOn(side)}',
                  ),
                  if (side != null && !_choosesSide)
                    tr('${side.label} strona', '${side.label} side'),
                ].join(' · '),
                style: styles.titleLarge,
              ),
              if (widget.previous case final previous?)
                ..._previousLines(context, previous, setsDone, side),
            ],
          ),
        ),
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
        SetForm(
          // Każdy zapisany wynik daje nowy formularz, a pierwsza seria
          // odświeża się także po zmianie ciężaru docelowego.
          key: _formFor((_results.length, suggestedWeight)),
          exercise: exercise,
          setIndex: setsDone,
          side: side,
          suggestedValue: firstSide?.value,
          suggestedWeight: suggestedWeight,
          onSave: _saveSet,
        ),
      ],
      if (_results.isNotEmpty)
        GroupedCard(
          children: [
            for (final (index, result) in _results.indexed)
              _SavedSet(
                number: exercise.setOfResult(index) + 1,
                result: result,
                onUndo: index == _results.length - 1 ? _undoSet : null,
              ),
          ],
        ),
    ];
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
    final accent = muted?.copyWith(
      color: theme.colorScheme.secondary,
      fontWeight: FontWeight.w600,
    );
    final planned = previous.log.exercise;
    final label = previous.advice?.isAfterBreak ?? false
        ? tr('Przed przerwą', 'Before the break')
        : previous.isComparable
        ? tr('Poprzednio', 'Last time')
        : planned == null
        ? tr('Ostatnio', 'Most recent')
        : tr(
            'Ostatnio przy ${planned.prescription}',
            'Most recent at ${planned.prescription}',
          );
    final advice = previous.advice;
    final repTarget = result == null ? null : advice?.repTarget(result.value);
    return [
      if (result != null)
        Text(
          '$label (${formatShortDate(previous.date)}): ${result.summary}',
          style: muted,
        ),
      if (advice?.note case final note?)
        Text(note, style: accent)
      else if (previous.weightIncreaseKg case final step?)
        Text(
          tr(
            '+${formatWeight(step)} kg: poprzednio wszystkie serie '
                'na górze zakresu',
            '+${formatWeight(step)} kg: last time every set hit the '
                'top of the range',
          ),
          style: accent,
        ),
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
      spacing: 10,
      children: [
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
      ],
    ),
  );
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
          if (exercise.group case final group?)
            Text(
              _describeBlock(group),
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
  exercise.prescription,
  if (exercise.reserveTargets.isNotEmpty)
    noBreak('${exercise.measure.reserveLabel} ${exercise.reserveText}'),
  if (exercise.pace case final pace?)
    exercise.measure == Measure.reps ? noBreak('tempo $pace') : pace,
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
