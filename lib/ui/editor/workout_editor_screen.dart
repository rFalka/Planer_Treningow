import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/exercise_library.dart';
import '../../domain/formatting.dart';
import '../../domain/list_editing.dart';
import '../../domain/workout.dart';
import 'editable_list.dart';
import 'exercise_form_screen.dart';
import 'exercise_list_screen.dart';
import 'name_dialog.dart';
import 'undo_messenger.dart';

/// Edycja jednego treningu: rozgrzewka i część główna w osobnych zakładkach.
///
/// Każda zmiana od razu trafia do [onChanged], więc nie ma przycisku zapisu
/// ani ryzyka utraty pracy.
class WorkoutEditorScreen extends StatefulWidget {
  const WorkoutEditorScreen({
    super.key,
    required this.workout,
    required this.knownPlans,
    required this.onChanged,
  });

  final Workout workout;

  /// Wszystkie plany, od edytowanego: źródło podpowiedzi i rozgrzewek.
  final List<TrainingPlan> Function() knownPlans;
  final void Function(Workout workout) onChanged;

  @override
  State<WorkoutEditorScreen> createState() => _WorkoutEditorScreenState();
}

class _WorkoutEditorScreenState extends State<WorkoutEditorScreen>
    with UndoMessenger {
  late Workout _workout = widget.workout;

  void _update(Workout workout) {
    hideMessage();
    setState(() => _workout = workout);
    widget.onChanged(workout);
  }

  void _setExercises(WorkoutPhase phase, List<Exercise> exercises) =>
      _update(_workout.withExercises(phase, exercises));

  void _remove(WorkoutPhase phase, List<Exercise> left, String name) {
    final before = _workout;
    _setExercises(phase, left);
    showMessage(
      'Usunięto: $name',
      action: 'Cofnij',
      onAction: () => _update(before),
    );
  }

  Future<void> _rename() async {
    final result = await showNameDialog(
      context,
      title: 'Nazwa treningu',
      nameHint: 'np. Workout A',
      descriptionHint: 'np. Poniedziałek',
      name: _workout.name,
      description: _workout.description,
    );
    if (result == null) return;
    _update(
      _workout.copyWith(name: result.name, description: result.description),
    );
  }

  Future<ExerciseFormResult?> _openForm(
    WorkoutPhase phase, [
    Exercise? initial,
  ]) => Navigator.of(context).push<ExerciseFormResult>(
    MaterialPageRoute(
      builder: (_) => ExerciseFormScreen(
        phase: phase,
        library: ExerciseLibrary(widget.knownPlans(), phase),
        initial: initial,
      ),
    ),
  );

  Future<void> _add(WorkoutPhase phase) async {
    var addAnother = true;
    while (addAnother && mounted) {
      final result = await _openForm(phase);
      if (result == null) return;
      _setExercises(
        phase,
        _workout.exercisesIn(phase).withAdded(result.exercise),
      );
      addAnother = result.addAnother;
    }
  }

  Future<void> _edit(WorkoutPhase phase, int index) async {
    final exercises = _workout.exercisesIn(phase);
    final result = await _openForm(phase, exercises[index]);
    if (result == null) return;
    _setExercises(phase, exercises.withReplaced(index, result.exercise));
  }

  Future<void> _pasteList() async {
    final exercises = await Navigator.of(context).push<List<Exercise>>(
      MaterialPageRoute(builder: (_) => const ExerciseListScreen()),
    );
    if (exercises != null) _appendWarmUp(exercises);
  }

  /// Ta sama rozgrzewka zwykle wraca w kilku treningach planu.
  Future<void> _copyWarmUp() async {
    const phase = WorkoutPhase.warmUp;
    final sources = [
      for (final plan in widget.knownPlans())
        for (final workout in plan.workouts)
          if (workout != _workout && workout.exercisesIn(phase).isNotEmpty)
            (plan: plan, workout: workout),
    ];
    if (sources.isEmpty) {
      showMessage('Żaden inny trening nie ma jeszcze rozgrzewki.');
      return;
    }
    final chosen = await showDialog<Workout>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Skopiuj rozgrzewkę'),
        children: [
          for (final (:plan, :workout) in sources)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(workout),
              child: Text(
                '${workout.name} (${workout.exercisesIn(phase).length})\n'
                '${plan.name}',
              ),
            ),
        ],
      ),
    );
    if (chosen != null) _appendWarmUp(chosen.exercisesIn(phase));
  }

  void _appendWarmUp(List<Exercise> exercises) => _setExercises(
    WorkoutPhase.warmUp,
    [..._workout.exercisesIn(WorkoutPhase.warmUp), ...exercises],
  );

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: WorkoutPhase.values.length,
      child: withMessenger(
        Scaffold(
          appBar: AppBar(
            title: Text(_workout.name),
            actions: [
              IconButton(
                onPressed: _rename,
                tooltip: 'Zmień nazwę',
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
            bottom: TabBar(
              tabs: [
                for (final phase in WorkoutPhase.values)
                  Tab(
                    text:
                        '${phase.label} '
                        '(${_workout.exercisesIn(phase).length})',
                  ),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              for (final phase in WorkoutPhase.values) _exercises(phase),
            ],
          ),
        ),
      ),
    );
  }

  Widget _exercises(WorkoutPhase phase) => EditableList<Exercise>(
    items: _workout.exercisesIn(phase),
    describe: _describe,
    duplicate: (exercise) => exercise,
    onOpen: (index) => _edit(phase, index),
    onChanged: (exercises) => _setExercises(phase, exercises),
    onRemoved: (left, name) => _remove(phase, left, name),
    emptyMessage: phase == WorkoutPhase.warmUp
        ? 'Rozgrzewka jest opcjonalna.'
        : 'Dodaj co najmniej jedno ćwiczenie główne.',
    footer: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        FilledButton.icon(
          onPressed: () => _add(phase),
          icon: const Icon(Icons.add),
          label: const Text('Dodaj ćwiczenie'),
        ),
        if (phase == WorkoutPhase.warmUp) ...[
          OutlinedButton.icon(
            onPressed: _pasteList,
            icon: const Icon(Icons.content_paste),
            label: const Text('Wklej listę z PDF'),
          ),
          OutlinedButton.icon(
            onPressed: _copyWarmUp,
            icon: const Icon(Icons.copy),
            label: const Text('Skopiuj z innego treningu'),
          ),
        ],
      ],
    ),
  );

  EditableRow _describe(Exercise exercise) => (
    label: exercise.group,
    title: exercise.name,
    subtitle: [
      '${exercise.sets} × ${exercise.target}',
      ?exercise.pace,
      if (exercise.reserveTargets.isNotEmpty)
        '${exercise.measure.reserveLabel} ${exercise.reserveTargets.join('-')}',
      if (exercise.hasRest) 'przerwa ${formatDuration(exercise.rest)}',
      if (exercise.hasSideRest)
        'między stronami ${formatDuration(exercise.sideRest)}',
    ].join(' · '),
  );
}
