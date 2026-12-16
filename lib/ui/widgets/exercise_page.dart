import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/exercise_blocks.dart';
import '../../domain/formatting.dart';
import '../../domain/set_result.dart';
import '../../domain/workout.dart';
import '../../domain/workout_session.dart';
import '../formatting.dart';
import '../theme.dart';
import 'countdown_dial.dart';
import 'grouped_card.dart';
import 'ramp_up_card.dart';
import 'set_form.dart';

/// Strona jednego ćwiczenia w trakcie treningu.
class ExercisePage extends StatefulWidget {
  const ExercisePage({
    super.key,
    required this.session,
    required this.stepIndex,
    required this.onChanged,
    required this.onSetSaved,
    required this.onSideRest,
  });

  final WorkoutSession session;
  final int stepIndex;

  /// Wywoływane po każdej zmianie w [session], żeby ekran się odświeżył.
  final VoidCallback onChanged;

  /// Wywoływane po zapisaniu serii: zaczyna się przerwa.
  final ValueChanged<SetResult> onSetSaved;

  /// Uruchamia przerwę przy zmianie strony.
  final VoidCallback onSideRest;

  @override
  State<ExercisePage> createState() => _ExercisePageState();
}

class _ExercisePageState extends State<ExercisePage> {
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

  WorkoutSession get _session => widget.session;
  int get _index => widget.stepIndex;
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
    widget.onChanged();
  }

  void _setTargetWeight(double? kilograms) {
    _session.setTargetWeight(_index, kilograms);
    widget.onChanged();
  }

  void _toggleRampSet(int setIndex) {
    _session.toggleRampSet(_index, setIndex);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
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
                    child: CountdownDial(duration: duration),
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
    final suggestedWeight =
        _results.lastOrNull?.weightKg ?? _session.targetWeightFor(_index);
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
        ),
      if (_canLogSet) ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Seria ${_results.length + 1} z ${exercise.sets}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        SetForm(
          // Pierwsza seria odświeża się także po zmianie ciężaru docelowego.
          key: _formFor((_results.length, suggestedWeight)),
          exercise: exercise,
          setIndex: _results.length,
          suggestedWeight: suggestedWeight,
          onSave: _saveSet,
        ),
      ],
      if (_results.isNotEmpty)
        GroupedCard(
          children: [
            for (final (index, result) in _results.indexed)
              _SavedSet(
                number: index + 1,
                result: result,
                onUndo: index == _results.length - 1 ? _undoSet : null,
              ),
          ],
        ),
    ];
  }

  Widget _actions(Exercise exercise) => Padding(
    padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (exercise.hasSideRest)
          FilledButton.tonalIcon(
            onPressed: widget.onSideRest,
            icon: const Icon(Icons.timer_outlined),
            label: Text('Zmiana strony ${formatDuration(exercise.sideRest)}'),
          ),
        FilledButton(
          onPressed: () => _form.currentState?.save(),
          style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
          child: const Text('Zapisz serię'),
        ),
      ],
    ),
  );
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
      subtitle: Text('Seria $number'),
      trailing: onUndo == null
          ? null
          : IconButton(
              onPressed: onUndo,
              tooltip: 'Cofnij serię',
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
    return size == 1 ? name : '$name · ${stepIndex - block.start + 1} z $size';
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
  '${exercise.sets} × ${exercise.target}',
  if (exercise.reserveTargets.isNotEmpty)
    noBreak(
      '${exercise.measure.reserveLabel} ${exercise.reserveTargets.join('-')}',
    ),
  if (exercise.pace case final pace?)
    exercise.measure == Measure.reps ? noBreak('tempo $pace') : pace,
].join(' · ');
