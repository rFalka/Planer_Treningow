import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/exercise_blocks.dart';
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

  /// Zmiana kilku ćwiczeń naraz albo usunięcie: od razu można ją cofnąć.
  void _setWithUndo(
    WorkoutPhase phase,
    List<Exercise> exercises,
    String message,
  ) {
    final before = _workout;
    _setExercises(phase, exercises);
    showMessage(message, action: 'Cofnij', onAction: () => _update(before));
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
    WorkoutPhase phase, {
    Exercise? initial,
    TargetBlock? block,
  }) => Navigator.of(context).push<ExerciseFormResult>(
    MaterialPageRoute(
      builder: (_) => ExerciseFormScreen(
        phase: phase,
        library: ExerciseLibrary(widget.knownPlans(), phase),
        initial: initial,
        block: block,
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

  Future<void> _addSuperset() async {
    final name = await _askBlockName('Nowa superseria');
    if (name == null) return;
    const phase = WorkoutPhase.main;
    final end = _workout.exercisesIn(phase).length;
    await _addToBlock(phase, name, (start: end, end: end));
  }

  /// Dodaje kolejne ćwiczenia na końcu bloku, aż użytkownik skończy.
  Future<void> _addToBlock(
    WorkoutPhase phase,
    String name,
    BlockRange block,
  ) async {
    var end = block.end;
    var addAnother = true;
    while (addAnother && mounted) {
      final exercises = _workout.exercisesIn(phase);
      final result = await _openForm(
        phase,
        block: (
          name: name,
          position: end - block.start + 1,
          previous: end > block.start ? exercises[end - 1] : null,
        ),
      );
      if (result == null) return;
      _setExercises(phase, exercises.withInserted(end, result.exercise));
      end++;
      addAnother = result.addAnother;
    }
  }

  Future<String?> _askBlockName(String title, {String name = ''}) async {
    final result = await showNameDialog(
      context,
      title: title,
      nameHint: 'np. Shoulder Superset',
      name: name,
    );
    return result?.name;
  }

  Future<void> _joinWithNext(WorkoutPhase phase, int index) async {
    final exercises = _workout.exercisesIn(phase);
    final name =
        exercises[index].group ??
        exercises[index + 1].group ??
        await _askBlockName('Nazwa superserii');
    if (name == null) return;
    _setExercises(phase, exercises.joinedWithNext(index, name));
  }

  EditableBlock? _blockAt(WorkoutPhase phase, int index) {
    final exercises = _workout.exercisesIn(phase);
    final name = exercises[index].group;
    if (name == null) return null;
    final block = exercises.blockAt(index);
    final isMain = phase == WorkoutPhase.main;
    return EditableBlock(
      title: name,
      isFirst: index == block.start,
      isLast: index == block.end - 1,
      hint: isMain && block.end - block.start == 1
          ? 'Dodaj drugie ćwiczenie, żeby wykonywać je na zmianę.'
          : null,
      actions: [
        (
          label: isMain ? 'Dodaj do superserii' : 'Dodaj do bloku',
          onSelected: () => _addToBlock(phase, name, block),
        ),
        (
          label: 'Zmień nazwę',
          onSelected: () async {
            final newName = await _askBlockName('Zmień nazwę', name: name);
            if (newName == null) return;
            _setExercises(phase, exercises.withBlockNamed(block, newName));
          },
        ),
        if (block.start > 0)
          (
            label: 'Przesuń wyżej',
            onSelected: () =>
                _setExercises(phase, exercises.withBlockMovedUp(block)),
          ),
        if (block.end < exercises.length)
          (
            label: 'Przesuń niżej',
            onSelected: () => _setExercises(
              phase,
              exercises.withBlockMovedUp(exercises.blockAt(block.end)),
            ),
          ),
        (
          label: isMain ? 'Rozłącz superserię' : 'Rozłącz blok',
          onSelected: () =>
              _setExercises(phase, exercises.withBlockNamed(block, null)),
        ),
        (
          label: isMain ? 'Usuń superserię' : 'Usuń blok',
          onSelected: () => _setWithUndo(phase, [
            ...exercises.take(block.start),
            ...exercises.skip(block.end),
          ], 'Usunięto: $name'),
        ),
      ],
    );
  }

  List<EditableAction> _blockActionsAt(WorkoutPhase phase, int index) {
    final exercises = _workout.exercisesIn(phase);
    final isMain = phase == WorkoutPhase.main;
    final endsBlock = exercises.blockAt(index).end == index + 1;
    return [
      if (isMain && endsBlock && index + 1 < exercises.length)
        (
          label: 'Połącz z następnym w superserię',
          onSelected: () => _joinWithNext(phase, index),
        ),
      if (exercises[index].group != null)
        (
          label: isMain ? 'Wyjmij z superserii' : 'Wyjmij z bloku',
          onSelected: () =>
              _setExercises(phase, exercises.takenOutOfBlock(index)),
        ),
    ];
  }

  Future<void> _edit(WorkoutPhase phase, int index) async {
    final exercises = _workout.exercisesIn(phase);
    final result = await _openForm(phase, initial: exercises[index]);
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

  void _appendWarmUp(List<Exercise> exercises) => _setWithUndo(
    WorkoutPhase.warmUp,
    [..._workout.exercisesIn(WorkoutPhase.warmUp), ...exercises],
    'Dodano ćwiczenia: ${exercises.length}',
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
    onRemoved: (left, name) => _setWithUndo(phase, left, 'Usunięto: $name'),
    move: (from, to) =>
        _workout.exercisesIn(phase).withMovedAmongBlocks(from, to),
    blockAt: (index) => _blockAt(phase, index),
    actionsAt: (index) => _blockActionsAt(phase, index),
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
        if (phase == WorkoutPhase.main)
          OutlinedButton.icon(
            onPressed: _addSuperset,
            icon: const Icon(Icons.link),
            label: const Text('Dodaj superserię'),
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
        if (_workout.exercisesIn(phase) case final all when all.isNotEmpty)
          TextButton.icon(
            onPressed: () => _setWithUndo(
              phase,
              const [],
              'Usunięto ćwiczenia: ${all.length}',
            ),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Usuń wszystkie'),
          ),
      ],
    ),
  );

  EditableRow _describe(Exercise exercise) => (
    // Nazwę bloku pokazuje wspólna ramka.
    label: null,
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
