import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/exercise_blocks.dart';
import '../../domain/exercise_library.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/list_editing.dart';
import '../../domain/plan_block.dart';
import '../../domain/set_result.dart';
import '../../domain/week_change.dart';
import '../../domain/workout.dart';
import '../../domain/training_plan.dart';
import '../formatting.dart';
import '../theme.dart';
import '../widgets/circle_button.dart';
import '../widgets/large_title_bar.dart';
import '../widgets/segmented_pills.dart';
import 'editable_list.dart';
import 'editor_actions.dart';
import 'endurance_form_screen.dart';
import 'exercise_form_screen.dart';
import 'exercise_list_screen.dart';
import 'name_dialog.dart';
import 'special_kind.dart';
import 'special_menu.dart';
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
    this.weeks,
  });

  final Workout workout;

  /// Tygodnie bloku, w którym jest trening; `null` w planie bez tygodni.
  final BlockWeeks? weeks;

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
          tr(
            '„${moved.first.name}” ma więcej serii, więc w superserii idzie '
                'pierwsze.',
            '“${moved.first.name}” has more sets, so it goes first in '
                'the superset.',
          ),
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
    showMessage(
      message,
      action: tr('Cofnij', 'Undo'),
      onAction: () => _update(before),
    );
  }

  Future<void> _rename() async {
    final result = await showNameDialog(
      context,
      title: tr('Nazwa treningu', 'Workout name'),
      nameHint: tr('np. Workout A', 'e.g. Workout A'),
      descriptionHint: tr('np. Nacisk na przysiad', 'e.g. Squat focus'),
      name: _workout.name,
      description: _workout.description,
      asksForDay: true,
      day: _workout.day,
    );
    if (result == null) return;
    _update(
      _workout.copyWith(
        name: result.name,
        description: result.description,
        day: () => result.day,
      ),
    );
  }

  Future<ExerciseFormResult?> _openForm(
    WorkoutPhase phase, {
    Exercise? initial,
    TargetBlock? block,
    List<Exercise> partners = const [],
    SpecialKind? special,
  }) => Navigator.of(context).push<ExerciseFormResult>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ExerciseFormScreen(
        phase: phase,
        library: ExerciseLibrary(
          widget.knownPlans(),
          phase,
          prefers: (exercise) => SpecialKind.ofExercise(exercise) == special,
        ),
        initial: initial,
        block: block,
        partners: partners,
        weeks: phase == WorkoutPhase.main ? widget.weeks : null,
        special: special,
      ),
    ),
  );

  Future<void> _addSpecial() async {
    final kind = await showSpecialMenu(context);
    if (kind != null && mounted) {
      await _add(WorkoutPhase.main, special: kind);
    }
  }

  Future<void> _add(WorkoutPhase phase, {SpecialKind? special}) async {
    var addAnother = true;
    while (addAnother && mounted) {
      final result = await _openForm(phase, special: special);
      if (result == null) return;
      _setExercises(
        phase,
        _workout.exercisesIn(phase).withAdded(result.exercise),
      );
      addAnother = result.addAnother;
    }
  }

  Future<void> _addSuperset() async {
    final name = await _askBlockName(tr('Nowa superseria', 'New superset'));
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
      nameHint: tr('np. Shoulder Superset', 'e.g. Shoulder Superset'),
      name: name,
    );
    return result?.name;
  }

  Future<void> _joinWithNext(WorkoutPhase phase, int index) async {
    final exercises = _workout.exercisesIn(phase);
    final name =
        exercises[index].group ??
        exercises[index + 1].group ??
        await _askBlockName(tr('Nazwa superserii', 'Superset name'));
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
          ? tr(
              'Dodaj drugie ćwiczenie, żeby wykonywać je na zmianę.',
              'Add a second exercise to alternate them.',
            )
          : null,
      actions: [
        (
          label: isMain
              ? tr('Dodaj do superserii', 'Add to the superset')
              : tr('Dodaj do bloku', 'Add to the block'),
          onSelected: () => _addToBlock(phase, name, block),
        ),
        (
          label: tr('Zmień nazwę', 'Rename'),
          onSelected: () async {
            final newName = await _askBlockName(
              tr('Zmień nazwę', 'Rename'),
              name: name,
            );
            if (newName == null) return;
            _setExercises(phase, exercises.withBlockNamed(block, newName));
          },
        ),
        if (block.start > 0)
          (
            label: tr('Przesuń wyżej', 'Move up'),
            onSelected: () =>
                _setExercises(phase, exercises.withBlockMovedUp(block)),
          ),
        if (block.end < exercises.length)
          (
            label: tr('Przesuń niżej', 'Move down'),
            onSelected: () => _setExercises(
              phase,
              exercises.withBlockMovedUp(exercises.blockAt(block.end)),
            ),
          ),
        (
          label: isMain
              ? tr('Rozłącz superserię', 'Split the superset')
              : tr('Rozłącz blok', 'Split the block'),
          onSelected: () =>
              _setExercises(phase, exercises.withBlockNamed(block, null)),
        ),
        (
          label: isMain
              ? tr('Usuń superserię', 'Delete the superset')
              : tr('Usuń blok', 'Delete the block'),
          onSelected: () => _setWithUndo(phase, [
            ...exercises.take(block.start),
            ...exercises.skip(block.end),
          ], tr('Usunięto: $name', 'Deleted: $name')),
        ),
      ],
    );
  }

  List<EditableAction> _blockActionsAt(WorkoutPhase phase, int index) {
    final exercises = _workout.exercisesIn(phase);
    final isMain = phase == WorkoutPhase.main;
    final endsBlock = exercises.blockAt(index).end == index + 1;
    return [
      if (isMain &&
          endsBlock &&
          index + 1 < exercises.length &&
          exercises[index].canBeGrouped &&
          exercises[index + 1].canBeGrouped)
        (
          label: tr(
            'Połącz z następnym w superserię',
            'Join with the next one as a superset',
          ),
          onSelected: () => _joinWithNext(phase, index),
        ),
      if (exercises[index].group != null)
        (
          label: isMain
              ? tr('Wyjmij z superserii', 'Take out of the superset')
              : tr('Wyjmij z bloku', 'Take out of the block'),
          onSelected: () =>
              _setExercises(phase, exercises.takenOutOfBlock(index)),
        ),
    ];
  }

  /// Dodaje trening wytrzymałościowy albo zmienia ten pod numerem [index].
  Future<void> _editEndurance({int? index}) async {
    const phase = WorkoutPhase.main;
    final exercise = await EnduranceFormScreen.open(
      context,
      library: ExerciseLibrary(widget.knownPlans(), phase, isEndurance: true),
      initial: switch (index) {
        final index? => _workout.exercisesIn(phase)[index] as EnduranceExercise,
        null => null,
      },
      weeks: widget.weeks,
    );
    if (exercise == null) return;
    final exercises = _workout.exercisesIn(phase);
    _setExercises(
      phase,
      index == null
          ? exercises.withAdded(exercise)
          : exercises.withReplaced(index, exercise),
    );
  }

  Future<void> _edit(WorkoutPhase phase, int index) async {
    final exercises = _workout.exercisesIn(phase);
    if (exercises[index] is EnduranceExercise) {
      return _editEndurance(index: index);
    }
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
    // Kolejne bloki planu mają zwykle te same treningi z tą samą rozgrzewką.
    final seen = <String>{};
    final sources = [
      for (final plan in widget.knownPlans())
        for (final workout in plan.workouts)
          if (workout != _workout && workout.exercisesIn(phase).isNotEmpty)
            if (seen.add(
              [
                plan.id,
                workout.name,
                for (final exercise in workout.exercisesIn(phase))
                  exercise.name,
              ].join('\n'),
            ))
              (plan: plan, workout: workout),
    ];
    if (sources.isEmpty) {
      showMessage(
        tr(
          'Żaden inny trening nie ma jeszcze rozgrzewki.',
          'No other workout has a warm-up yet.',
        ),
      );
      return;
    }
    final chosen = await showDialog<Workout>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(tr('Skopiuj rozgrzewkę', 'Copy a warm-up')),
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
    tr(
      'Dodano ćwiczenia: ${exercises.length}',
      'Exercises added: ${exercises.length}',
    ),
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
              tooltip: tr('Zmień nazwę', 'Rename'),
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
    onRemoved: (left, name) =>
        _setWithUndo(phase, left, tr('Usunięto: $name', 'Deleted: $name')),
    move: (from, to) =>
        _workout.exercisesIn(phase).withMovedAmongBlocks(from, to),
    blockAt: (index) => _blockAt(phase, index),
    actionsAt: (index) => _blockActionsAt(phase, index),
    emptyMessage: phase == WorkoutPhase.warmUp
        ? tr('Rozgrzewka jest opcjonalna.', 'The warm-up is optional.')
        : tr(
            'Dodaj co najmniej jedno ćwiczenie główne.',
            'Add at least one main exercise.',
          ),
    footer: phase == WorkoutPhase.warmUp
        ? TextButton.icon(
            onPressed: _copyWarmUp,
            icon: const Icon(Icons.copy_rounded),
            label: Text(
              tr('Skopiuj z innego treningu', 'Copy from another workout'),
            ),
          )
        : TextButton.icon(
            onPressed: _editEndurance,
            icon: const Icon(Icons.directions_run_rounded),
            label: Text(
              tr('Dodaj trening wytrzymałościowy', 'Add an endurance workout'),
            ),
          ),
  );

  /// Zwykłe ćwiczenie jest zawsze w prawym dolnym rogu, pod kciukiem.
  Widget _actions(WorkoutPhase phase) {
    final exercises = _workout.exercisesIn(phase);
    final add = EditorAction(
      icon: Icons.add_rounded,
      label: tr('Ćwiczenie', 'Exercise'),
      description: tr('Dodaj ćwiczenie', 'Add an exercise'),
      isMain: true,
      onPressed: () => _add(phase),
    );
    final deleteAll = CircleButton(
      icon: Icons.delete_outline_rounded,
      tooltip: tr('Usuń wszystkie ćwiczenia', 'Delete all exercises'),
      size: 56,
      color: Theme.of(context).colorScheme.error,
      background: Theme.of(context).colorScheme.surfaceContainerHighest,
      onPressed: () => _setWithUndo(
        phase,
        const [],
        tr(
          'Usunięto ćwiczenia: ${exercises.length}',
          'Exercises deleted: ${exercises.length}',
        ),
      ),
    );
    return switch (phase) {
      WorkoutPhase.warmUp => EditorActions(
        children: [
          if (exercises.isNotEmpty) deleteAll,
          EditorAction(
            icon: Icons.content_paste_rounded,
            label: tr('Wklej z PDF', 'Paste from PDF'),
            description: tr('Wklej listę z PDF', 'Paste a list from a PDF'),
            onPressed: _pasteList,
          ),
          add,
        ],
      ),
      WorkoutPhase.main => EditorActions(
        above: [
          EditorAction(
            icon: Icons.link_rounded,
            label: tr('Superseria', 'Superset'),
            description: tr('Dodaj superserię', 'Add a superset'),
            onPressed: _addSuperset,
          ),
          EditorAction(
            icon: Icons.auto_awesome_rounded,
            label: tr('Specjalistyczne', 'Specialist'),
            description: tr(
              'Dodaj technikę specjalistyczną, np. klaster',
              'Add a specialist technique, e.g. a cluster set',
            ),
            onPressed: _addSpecial,
          ),
        ],
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: exercises.isEmpty ? null : deleteAll,
            ),
          ),
          add,
        ],
      ),
    };
  }

  EditableRow _describe(Exercise exercise) => exercise is EnduranceExercise
      ? _describeEndurance(exercise)
      : _describeSets(exercise);

  EditableRow _describeEndurance(EnduranceExercise exercise) {
    final changes = [
      for (final change in exercise.changes)
        if (change.fromWeek <= (widget.weeks?.count ?? 0)) change,
    ].length;
    return (
      label: exercise.equipmentLabel,
      title: exercise.name,
      subtitle: [
        exercise.goal,
        noBreak(
          tr(
            'razem ${exercise.protocol.total}',
            '${exercise.protocol.total} in total',
          ),
        ),
        if (changes > 0)
          noBreak(
            tr(
              '${countOf(changes, 'zmiana', 'zmiany', 'zmian')} w kolejnych '
                  'tygodniach',
              '${countOf(changes, 'change', 'changes', 'changes')} in later '
                  'weeks',
            ),
          ),
      ].join(' · '),
    );
  }

  EditableRow _describeSets(Exercise exercise) => (
    // Nazwę bloku pokazuje wspólna ramka.
    label: exercise.techniqueName,
    title: exercise.name,
    subtitle: [
      keepUnits(exercise.prescription),
      if (exercise is SpecialExercise) ?exercise.manner else ?exercise.pace,
      if (exercise.reserveTargets.isNotEmpty)
        noBreak(
          '${exercise.measure.reserveLabel} '
          '${exercise.reserveText}',
        ),
      if (exercise.hasRest)
        noBreak(
          tr(
            'przerwa ${formatDuration(exercise.rest)}',
            'rest ${formatDuration(exercise.rest)}',
          ),
        ),
      if (exercise.hasSideRest)
        noBreak(
          tr(
            'między stronami ${formatDuration(exercise.sideRest)}',
            'between sides ${formatDuration(exercise.sideRest)}',
          ),
        ),
      if (exercise.startSide case final side?)
        noBreak(
          tr('od ${side.genitive} strony', '${side.genitive} side first'),
        ),
      if (exercise.usesBodyweight)
        noBreak(tr('z masą ciała', 'with body weight')),
      if (exercise.tracksWeight &&
          exercise.weightStepKg != Exercise.defaultWeightStepKg)
        noBreak(
          tr(
            'skok ${formatWeight(exercise.weightStepKg)} kg',
            'step ${formatWeight(exercise.weightStepKg)} kg',
          ),
        ),
      if (widget.weeks case final weeks?)
        for (final change in exercise.changes)
          if (change.fromWeek <= weeks.count)
            _describeChange(weeks, change, exercise.measure),
    ].join(' · '),
  );
}

/// Zmiana tygodniowa z numerem tygodnia w całym planie, np. „od tyg. 3: 3
/// serie”.
String _describeChange(BlockWeeks weeks, WeekChange change, Measure measure) {
  final week = weeks.first + change.fromWeek - 1;
  final text = change.describe(measure: measure);
  return '${noBreak(tr('od tyg. $week:', 'from week $week:'))} $text';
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
