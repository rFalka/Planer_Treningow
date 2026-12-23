import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/training_plan.dart';
import '../widgets/circle_button.dart';
import '../widgets/large_title_bar.dart';
import 'block_dialog.dart';
import 'editor_actions.dart';
import 'plan_draft.dart';
import 'undo_messenger.dart';
import 'workout_list.dart';

/// Tygodnie bloku, a gdy nazwa tego nie mówi, także to, że jest deloadem,
/// np. „Tydzień 5 · deload”.
String describeBlock(TrainingPlan plan, int index) => [
  plan.weeksLabel(index),
  if (plan.blocks[index].needsDeloadMark) 'deload',
].join(' · ');

/// Edycja jednego bloku planu: nazwa, liczba tygodni i lista treningów.
class BlockEditorScreen extends StatefulWidget {
  const BlockEditorScreen({
    super.key,
    required this.draft,
    required this.index,
  });

  final PlanDraft draft;
  final int index;

  @override
  State<BlockEditorScreen> createState() => _BlockEditorScreenState();
}

class _BlockEditorScreenState extends State<BlockEditorScreen>
    with UndoMessenger, PlanDraftEditing, WorkoutListEditing {
  @override
  PlanDraft get draft => widget.draft;

  @override
  int get blockIndex => widget.index;

  Future<void> _edit() async {
    final block = plan.blocks[blockIndex];
    final result = await showBlockDialog(
      context,
      title: tr('Blok', 'Block'),
      block: block,
      action: tr('Zapisz', 'Save'),
    );
    if (result == null) return;
    updatePlan(
      plan.withBlock(
        blockIndex,
        block.copyWith(
          name: result.name,
          weeks: () => result.weeks,
          isDeload: result.isDeload,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => withMessenger(
    Scaffold(
      appBar: LargeTitleBar(
        title: plan.blockName(blockIndex),
        bottom: TitleCaption(describeBlock(plan, blockIndex)),
        actions: [
          CircleButton(
            icon: Icons.edit_outlined,
            tooltip: tr('Zmień blok', 'Change the block'),
            onPressed: _edit,
          ),
        ],
      ),
      body: workoutList(
        emptyMessage: tr(
          'Blok nie ma jeszcze treningów.',
          'The block has no workouts yet.',
        ),
      ),
      bottomNavigationBar: EditorActions(children: [addWorkoutAction]),
    ),
  );
}
