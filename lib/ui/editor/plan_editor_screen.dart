import 'package:material_ui/material_ui.dart';

import '../../data/plan_repository.dart';
import '../../domain/errors.dart';
import '../../domain/list_editing.dart';
import '../../domain/workout.dart';
import '../widgets/circle_button.dart';
import '../widgets/large_title_bar.dart';
import 'editable_list.dart';
import 'editor_actions.dart';
import 'name_dialog.dart';
import 'undo_messenger.dart';
import 'workout_editor_screen.dart';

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

  void _update(TrainingPlan plan) {
    hideMessage();
    setState(() => _plan = plan);
    _save();
  }

  void _setWorkouts(List<Workout> workouts) =>
      _update(_plan.copyWith(workouts: workouts));

  Future<void> _save() async {
    try {
      await widget.repository.save(_plan);
    } on AppException catch (error) {
      if (!mounted) return;
      showMessage(error.message, action: 'Ponów', onAction: _save);
    }
  }

  void _remove(List<Workout> left, String name) {
    final before = _plan;
    _setWorkouts(left);
    showMessage(
      'Usunięto: $name',
      action: 'Cofnij',
      onAction: () => _update(before),
    );
  }

  Future<void> _rename() async {
    final result = await showNameDialog(
      context,
      title: 'Nazwa planu',
      nameHint: 'np. OHP + podciąganie',
      descriptionHint: 'np. Blok 1, 6 tygodni',
      name: _plan.name,
      description: _plan.description,
    );
    if (result == null) return;
    _update(_plan.copyWith(name: result.name, description: result.description));
  }

  Future<void> _add() async {
    final result = await showNameDialog(
      context,
      title: 'Nowy trening',
      nameHint: 'np. Workout A',
      descriptionHint: 'np. Poniedziałek',
    );
    if (result == null || !mounted) return;
    _setWorkouts(
      _plan.workouts.withAdded(
        Workout(name: result.name, description: result.description),
      ),
    );
    await _open(_plan.workouts.length - 1);
  }

  Future<void> _open(int index) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => WorkoutEditorScreen(
        workout: _plan.workouts[index],
        knownPlans: () => [_plan, ...widget.otherPlans],
        onChanged: (workout) =>
            _setWorkouts(_plan.workouts.withReplaced(index, workout)),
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
              tooltip: 'Zmień nazwę',
              onPressed: _rename,
            ),
          ],
        ),
        body: EditableList<Workout>(
          items: _plan.workouts,
          describe: (workout) => (
            label: workout.description.isEmpty ? null : workout.description,
            title: workout.name,
            subtitle: [
              for (final phase in WorkoutPhase.values)
                '${phase.label}: ${workout.exercisesIn(phase).length}',
            ].join(' · '),
          ),
          duplicate: (workout) =>
              workout.copyWith(name: '${workout.name} (kopia)'),
          onOpen: _open,
          onChanged: _setWorkouts,
          onRemoved: _remove,
          emptyMessage: 'Plan nie ma jeszcze treningów.',
          footer: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Card(
              child: SwitchListTile(
                contentPadding: const EdgeInsets.only(left: 18, right: 12),
                title: const Text('Podpowiedzi asystenta'),
                subtitle: const Text(
                  'Ciężar i cel powtórzeń na kolejny trening. Wyłącz, jeśli '
                  'plan ma być wykonywany dokładnie tak, jak jest napisany, '
                  'także u osób, którym go udostępnisz.',
                ),
                value: _plan.assistantEnabled,
                onChanged: (value) =>
                    _update(_plan.copyWith(assistantEnabled: value)),
              ),
            ),
          ),
        ),
        bottomNavigationBar: EditorActions(
          children: [
            EditorAction(
              icon: Icons.add_rounded,
              label: 'Trening',
              description: 'Dodaj trening',
              isMain: true,
              onPressed: _add,
            ),
          ],
        ),
      ),
    );
  }
}
