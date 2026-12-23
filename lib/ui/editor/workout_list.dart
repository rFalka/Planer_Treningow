import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/list_editing.dart';
import '../../domain/training_plan.dart';
import '../../domain/workout.dart';
import 'editable_list.dart';
import 'editor_actions.dart';
import 'name_dialog.dart';
import 'plan_draft.dart';
import 'undo_messenger.dart';
import 'workout_editor_screen.dart';

/// Lista treningów jednego bloku. Ta sama jest w planie bez tygodni i na
/// ekranie bloku.
mixin WorkoutListEditing<T extends StatefulWidget>
    on State<T>, UndoMessenger<T>, PlanDraftEditing<T> {
  /// Blok, którego treningi widać na liście.
  int get blockIndex;

  List<Workout> get _workouts => plan.blocks[blockIndex].workouts;

  TrainingPlan _with(List<Workout> workouts) => plan.withBlock(
    blockIndex,
    plan.blocks[blockIndex].copyWith(workouts: workouts),
  );

  Future<void> _add() async {
    final result = await showNameDialog(
      context,
      title: tr('Nowy trening', 'New workout'),
      nameHint: tr('np. Workout A', 'e.g. Workout A'),
      descriptionHint: tr('np. Nacisk na przysiad', 'e.g. Squat focus'),
      asksForDay: true,
    );
    if (result == null || !mounted) return;
    updatePlan(
      _with(
        _workouts.withAdded(
          Workout(
            name: result.name,
            description: result.description,
            day: result.day,
          ),
        ),
      ),
    );
    await _open(_workouts.length - 1);
  }

  Future<void> _open(int index) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => WorkoutEditorScreen(
        workout: _workouts[index],
        weeks: plan.weeksOf(blockIndex),
        knownPlans: () => [plan, ...draft.otherPlans],
        onChanged: (workout) =>
            updatePlan(plan.withWorkout(blockIndex, index, workout)),
      ),
    ),
  );

  Widget workoutList({required String emptyMessage, Widget? footer}) =>
      EditableList<Workout>(
        items: _workouts,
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
        onChanged: (workouts) => updatePlan(_with(workouts)),
        onRemoved: (left, name) => updateAfterRemoval(_with(left), name),
        emptyMessage: emptyMessage,
        footer: footer,
      );

  EditorAction get addWorkoutAction => EditorAction(
    icon: Icons.add_rounded,
    label: tr('Trening', 'Workout'),
    description: tr('Dodaj trening', 'Add a workout'),
    isMain: true,
    onPressed: _add,
  );
}
