import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/exercise_blocks.dart';
import '../../domain/exercise_library.dart';
import '../../domain/formatting.dart';
import '../../domain/list_editing.dart';
import '../../domain/workout.dart';
import '../formatting.dart';
import '../theme.dart';
import '../widgets/circle_button.dart';
import '../widgets/large_title_bar.dart';
import '../widgets/segmented_pills.dart';
import 'editable_list.dart';
import 'editor_actions.dart';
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
  WorkoutPhase _phase = WorkoutPhase.warmUp;

  void _update(Workout workout) {
    hideMessage();
    setState(() => _workout = workout);
    widget.onChanged(workout);
  }

  /// W części głównej pilnuje zasad superserii: różnica serii najwyżej 1,
  /// a ćwiczenie z większą liczbą serii idzie pierwsze, o czym mówi
  /// komunikat. Zwraca, czy zmiana weszła.
  bool _setExercises(WorkoutPhase phase, List<Exercise> exercises) {
    if (phase == WorkoutPhase.main) {
      if (exercises.supersetSetsProblem case final problem?) {
        showMessage(problem);
        return false;
      }
      final ordered = exercises.withSupersetsOrdered();
      final moved = [
        for (final (index, exercise) in ordered.indexed)
          if (!identical(exercise, exercises[index]) &&
              index == ordered.blockAt(index).start)
            exercise,
      ];
      _update(_workout.withExercises(phase, exercises));
      if (moved.isNotEmpty) {
        showMessage(
          '„${moved.first.name}” ma więcej serii, więc w superserii idzie '
          'pierwsze.',
        );
      }
      return true;
    }
    _update(_workout.withExercises(phase, exercises));
    return true;
  }

  /// Zmiana kilku ćwiczeń naraz albo usunięcie: od razu można ją cofnąć.
  void _setWithUndo(
    WorkoutPhase phase,
    List<Exercise> exercises,
    String message,
  ) {
    final before = _workout;
    if (!_setExercises(phase, exercises)) return;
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
    List<Exercise> partners = const [],
  }) => Navigator.of(context).push<ExerciseFormResult>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ExerciseFormScreen(
        phase: phase,
        library: ExerciseLibrary(widget.knownPlans(), phase),
        initial: initial,
        block: block,
        partners: partners,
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
        partners: exercises.sublist(block.start, end),
      );
      if (result == null) return;
      if (!_setExercises(phase, exercises.withInserted(end, result.exercise))) {
        return;
      }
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
      color: phaseColor(Theme.of(context).colorScheme, phase),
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
    final block = exercises[index].group == null
        ? (start: index, end: index + 1)
        : exercises.blockAt(index);
    final result = await _openForm(
      phase,
      initial: exercises[index],
      partners: [
        for (var other = block.start; other < block.end; other++)
          if (other != index) exercises[other],
      ],
    );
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
    return withMessenger(
      Scaffold(
        appBar: LargeTitleBar(
          title: _workout.name,
          actions: [
            CircleButton(
              icon: Icons.edit_outlined,
              tooltip: 'Zmień nazwę',
              onPressed: _rename,
            ),
          ],
          bottom: _PhaseTabs(
            workout: _workout,
            selected: _phase,
            onSelected: (phase) => setState(() => _phase = phase),
          ),
        ),
        body: IndexedStack(
          index: _phase.index,
          children: [
            for (final phase in WorkoutPhase.values) _exercises(phase),
          ],
        ),
        bottomNavigationBar: _actions(_phase),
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
    footer: phase == WorkoutPhase.warmUp
        ? TextButton.icon(
            onPressed: _copyWarmUp,
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Skopiuj z innego treningu'),
          )
        : null,
  );

  Widget _actions(WorkoutPhase phase) {
    final exercises = _workout.exercisesIn(phase);
    return EditorActions(
      children: [
        EditorAction(
          icon: Icons.add_rounded,
          label: 'Ćwiczenie',
          description: 'Dodaj ćwiczenie',
          isMain: true,
          onPressed: () => _add(phase),
        ),
        switch (phase) {
          WorkoutPhase.warmUp => EditorAction(
            icon: Icons.content_paste_rounded,
            label: 'Wklej z PDF',
            description: 'Wklej listę z PDF',
            onPressed: _pasteList,
          ),
          WorkoutPhase.main => EditorAction(
            icon: Icons.link_rounded,
            label: 'Superseria',
            description: 'Dodaj superserię',
            onPressed: _addSuperset,
          ),
        },
        if (exercises.isNotEmpty)
          CircleButton(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Usuń wszystkie ćwiczenia',
            size: 56,
            color: Theme.of(context).colorScheme.error,
            background: Theme.of(context).colorScheme.surfaceContainerHighest,
            onPressed: () => _setWithUndo(
              phase,
              const [],
              'Usunięto ćwiczenia: ${exercises.length}',
            ),
          ),
      ],
    );
  }

  EditableRow _describe(Exercise exercise) => (
    // Nazwę bloku pokazuje wspólna ramka.
    label: null,
    title: exercise.name,
    subtitle: [
      '${exercise.sets} × ${exercise.target}',
      ?exercise.pace,
      if (exercise.reserveTargets.isNotEmpty)
        noBreak(
          '${exercise.measure.reserveLabel} '
          '${exercise.reserveTargets.join('-')}',
        ),
      if (exercise.hasRest) noBreak('przerwa ${formatDuration(exercise.rest)}'),
      if (exercise.hasSideRest)
        noBreak('między stronami ${formatDuration(exercise.sideRest)}'),
      if (exercise.startSide case final side?)
        noBreak('od ${side.genitive} strony'),
      if (exercise.usesBodyweight) noBreak('z masą ciała'),
      if (exercise.tracksWeight &&
          exercise.weightStepKg != Exercise.defaultWeightStepKg)
        noBreak('skok ${formatWeight(exercise.weightStepKg)} kg'),
    ].join(' · '),
  );
}

/// Przełącznik części treningu z liczbą ćwiczeń.
class _PhaseTabs extends StatelessWidget implements PreferredSizeWidget {
  const _PhaseTabs({
    required this.workout,
    required this.selected,
    required this.onSelected,
  });

  final Workout workout;
  final WorkoutPhase selected;
  final ValueChanged<WorkoutPhase> onSelected;

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 4),
    child: SegmentedPills(
      labels: [
        for (final phase in WorkoutPhase.values)
          '${phase.label} (${workout.exercisesIn(phase).length})',
      ],
      selected: selected.index,
      onSelected: (index) => onSelected(WorkoutPhase.values[index]),
    ),
  );
}
