import 'package:material_ui/material_ui.dart';

import '../../data/plan_repository.dart';
import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/language.dart';
import '../../domain/list_editing.dart';
import '../../domain/workout.dart';
import '../../domain/training_plan.dart';
import '../formatting.dart';
import '../widgets/circle_button.dart';
import '../widgets/large_title_bar.dart';
import 'editable_list.dart';
import 'editor_actions.dart';
import 'name_dialog.dart';
import 'test_day_form_screen.dart';
import 'undo_messenger.dart';
import 'workout_editor_screen.dart';
import '../widgets/tile_description.dart';

/// Edycja planu: jego nazwa i lista treningów. Zapisuje po każdej zmianie.
class PlanEditorScreen extends StatefulWidget {
  const PlanEditorScreen({
    super.key,
    required this.plan,
    required this.otherPlans,
    required this.repository,
  });

  final TrainingPlan plan;

  /// Pozostałe plany, z których można brać ćwiczenia i rozgrzewki.
  final List<TrainingPlan> otherPlans;
  final EditablePlanRepository repository;

  @override
  State<PlanEditorScreen> createState() => _PlanEditorScreenState();
}

class _PlanEditorScreenState extends State<PlanEditorScreen>
    with UndoMessenger {
  late TrainingPlan _plan = widget.plan;

  /// Ćwiczenia siłowe z ciężarem albo z masą ciała, każde raz, do testu.
  List<StrengthExercise> get _testable {
    final seen = <String>{};
    return [
      for (final workout in _plan.workouts)
        for (final exercise in workout.exercisesIn(WorkoutPhase.main))
          if (exercise is StrengthExercise &&
              (exercise.tracksWeight || exercise.usesBodyweight) &&
              seen.add(exerciseKey(exercise.name)))
            exercise,
    ];
  }

  Future<void> _editTest(int? index) async {
    final test = await TestDayFormScreen.open(
      context,
      exercises: _testable,
      initial: index == null ? null : _plan.fixedTests[index],
    );
    if (test == null) return;
    final tests = [..._plan.fixedTests];
    if (index == null) {
      tests.add(test);
    } else {
      tests[index] = test;
    }
    _update(_plan.copyWith(fixedTests: tests));
  }

  void _removeTest(int index) {
    _update(_plan.copyWith(fixedTests: [..._plan.fixedTests]..removeAt(index)));
  }

  /// Daty testu planu z taperem i przyciskiem dodania.
  Widget _testsCard(BuildContext context) => Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: const EdgeInsets.only(left: 18, right: 12),
          title: Text(tr('Daty testu', 'Test dates')),
          subtitle: TileDescription(
            tr(
              'Test 1RM, xRM, maks. powtórzeń albo AMRAP. Przed testem '
                  'aplikacja robi taper albo zostawia własny taper planu.',
              '1RM, xRM, max reps or AMRAP test. Before the test the app '
                  'adds a taper or keeps the plan’s own one.',
            ),
          ),
        ),
        for (final (index, test) in _plan.fixedTests.indexed)
          ListTile(
            contentPadding: const EdgeInsets.only(left: 18, right: 4),
            title: Text(
              tr(
                '${formatShortDate(test.date)} · taper ${test.taper.label.toLowerCase()}',
                '${formatShortDate(test.date)} · taper: '
                    '${test.taper.label.toLowerCase()}',
              ),
            ),
            subtitle: TileDescription(
              [
                for (final exercise in test.exercises)
                  if (_plan.strengthExerciseNamed(exercise.name) == null)
                    tr(
                      '${exercise.name} (nie ma go w planie)',
                      '${exercise.name} (not in the plan)',
                    )
                  else
                    '${exercise.name} ${exercise.label}',
              ].join(', '),
            ),
            onTap: () => _editTest(index),
            trailing: IconButton(
              tooltip: tr(
                'Usuń test ${formatShortDate(test.date)}',
                'Delete the ${formatShortDate(test.date)} test',
              ),
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _removeTest(index),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _editTest(null),
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('Dodaj datę testu', 'Add a test date')),
            ),
          ),
        ),
      ],
    ),
  );

  void _update(TrainingPlan plan) {
    hideMessage();
    setState(() => _plan = plan);
    _save();
  }

  void _setWorkouts(List<Workout> workouts) => _update(
    _plan.withBlock(0, _plan.blocks.first.copyWith(workouts: workouts)),
  );

  Future<void> _save() async {
    try {
      await widget.repository.save(_plan);
    } on AppException catch (error) {
      if (!mounted) return;
      showMessage(error.message, action: tr('Ponów', 'Redo'), onAction: _save);
    }
  }

  void _remove(List<Workout> left, String name) {
    final before = _plan;
    _setWorkouts(left);
    showMessage(
      tr('Usunięto: $name', 'Deleted: $name'),
      action: tr('Cofnij', 'Undo'),
      onAction: () => _update(before),
    );
  }

  Future<void> _rename() async {
    final result = await showNameDialog(
      context,
      title: tr('Nazwa planu', 'Plan name'),
      nameHint: tr('np. OHP + podciąganie', 'e.g. OHP + pull-ups'),
      descriptionHint: tr('np. Blok 1, 6 tygodni', 'e.g. Block 1, 6 weeks'),
      name: _plan.name,
      description: _plan.description,
    );
    if (result == null) return;
    _update(_plan.copyWith(name: result.name, description: result.description));
  }

  Future<void> _add() async {
    final result = await showNameDialog(
      context,
      title: tr('Nowy trening', 'New workout'),
      nameHint: tr('np. Workout A', 'e.g. Workout A'),
      descriptionHint: tr('np. Nacisk na przysiad', 'e.g. Squat focus'),
      asksForDay: true,
    );
    if (result == null || !mounted) return;
    _setWorkouts(
      _plan.workouts.withAdded(
        Workout(
          name: result.name,
          description: result.description,
          day: result.day,
        ),
      ),
    );
    await _open(_plan.workouts.length - 1);
  }

  Future<void> _open(int index) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => WorkoutEditorScreen(
        workout: _plan.workouts[index],
        knownPlans: () => [_plan, ...widget.otherPlans],
        onChanged: (workout) => _update(_plan.withWorkout(0, index, workout)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return withMessenger(
      Scaffold(
        appBar: LargeTitleBar(
          title: _plan.name,
          actions: [
            CircleButton(
              icon: Icons.edit_outlined,
              tooltip: tr('Zmień nazwę', 'Rename'),
              onPressed: _rename,
            ),
          ],
        ),
        body: EditableList<Workout>(
          items: _plan.workouts,
          describe: (workout) => (
            label: workout.caption.isEmpty ? null : workout.caption,
            title: workout.name,
            subtitle: [
              for (final phase in WorkoutPhase.values)
                '${phase.label}: ${workout.exercisesIn(phase).length}',
            ].join(' · '),
          ),
          duplicate: (workout) => workout.copyWith(
            name: tr('${workout.name} (kopia)', '${workout.name} (copy)'),
          ),
          onOpen: _open,
          onChanged: _setWorkouts,
          onRemoved: _remove,
          emptyMessage: tr(
            'Plan nie ma jeszcze treningów.',
            'The plan has no workouts yet.',
          ),
          footer: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                Card(
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.only(left: 18, right: 12),
                    title: Text(
                      tr('Podpowiedzi asystenta', 'Assistant suggestions'),
                    ),
                    subtitle: TileDescription(
                      tr(
                        'Ciężar i cel powtórzeń na kolejny trening. Wyłącz, '
                            'jeśli plan ma być wykonywany dokładnie tak, jak jest '
                            'napisany, także u osób, którym go udostępnisz.',
                        'Weight and rep target for the next workout. Turn off if '
                            'the plan should be done exactly as written, also by the '
                            'people you share it with.',
                      ),
                    ),
                    value: _plan.assistantEnabled,
                    onChanged: (value) =>
                        _update(_plan.copyWith(assistantEnabled: value)),
                  ),
                ),
                _testsCard(context),
              ],
            ),
          ),
        ),
        bottomNavigationBar: EditorActions(
          children: [
            EditorAction(
              icon: Icons.add_rounded,
              label: tr('Trening', 'Workout'),
              description: tr('Dodaj trening', 'Add a workout'),
              isMain: true,
              onPressed: _add,
            ),
          ],
        ),
      ),
    );
  }
}
