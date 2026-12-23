import 'package:material_ui/material_ui.dart';

import '../../data/plan_repository.dart';
import '../../domain/exercise.dart';
import '../../domain/language.dart';
import '../../domain/list_editing.dart';
import '../../domain/plan_block.dart';
import '../../domain/strength_test.dart';
import '../../domain/training_plan.dart';
import '../../domain/workout.dart';
import '../formatting.dart';
import '../widgets/circle_button.dart';
import '../widgets/large_title_bar.dart';
import '../widgets/tile_description.dart';
import 'block_dialog.dart';
import 'block_editor_screen.dart';
import 'editable_list.dart';
import 'editor_actions.dart';
import 'name_dialog.dart';
import 'plan_draft.dart';
import 'test_day_form_screen.dart';
import 'undo_messenger.dart';
import 'workout_list.dart';

/// Edycja planu: nazwa, bloki i testy, a w planie bez tygodni od razu lista
/// treningów. Zapisuje po każdej zmianie.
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

/// Test na liście: gdzie jest w planie i kiedy.
typedef _TestEntry = ({PlannedTest test, int? blockIndex, int index});

class _PlanEditorScreenState extends State<PlanEditorScreen>
    with UndoMessenger, PlanDraftEditing, WorkoutListEditing {
  @override
  late final draft = PlanDraft(
    widget.plan,
    repository: widget.repository,
    otherPlans: widget.otherPlans,
  );

  /// Plan bez tygodni ma jeden blok.
  @override
  int get blockIndex => 0;

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  /// Ćwiczenia siłowe z ciężarem albo z masą ciała, każde raz, do testu.
  List<StrengthExercise> get _testable {
    final seen = <String>{};
    return [
      for (final workout in plan.workouts)
        for (final exercise in workout.exercisesIn(WorkoutPhase.main))
          if (exercise is StrengthExercise &&
              (exercise.tracksWeight || exercise.usesBodyweight) &&
              seen.add(exerciseKey(exercise.name)))
            exercise,
    ];
  }

  List<_TestEntry> get _tests => [
    for (final (blockIndex, block) in plan.blocks.indexed)
      for (final (index, test) in block.tests.indexed)
        (test: test, blockIndex: blockIndex, index: index),
    for (final (index, test) in plan.fixedTests.indexed)
      (test: test, blockIndex: null, index: index),
  ];

  TrainingPlan _withoutTest(_TestEntry entry) => switch (entry.blockIndex) {
    final blockIndex? => plan.withBlock(
      blockIndex,
      plan.blocks[blockIndex].copyWith(
        tests: plan.blocks[blockIndex].tests.without(entry.index),
      ),
    ),
    null => plan.copyWith(fixedTests: plan.fixedTests.without(entry.index)),
  };

  Future<void> _editTest(_TestEntry? entry) async {
    final result = await TestDayFormScreen.open(
      context,
      plan: plan,
      exercises: _testable,
      initial: entry?.test,
      initialBlock: entry?.blockIndex,
    );
    if (result == null) return;
    final left = entry == null ? plan : _withoutTest(entry);
    updatePlan(switch (result) {
      (test: final BlockTest test, :final blockIndex?) => left.withBlock(
        blockIndex,
        left.blocks[blockIndex].copyWith(
          tests: left.blocks[blockIndex].tests.withAdded(test),
        ),
      ),
      (test: final TestDay test, blockIndex: _) => left.copyWith(
        fixedTests: left.fixedTests.withAdded(test),
      ),
      _ => plan,
    });
  }

  /// Termin testu: data albo tydzień planu, a po wybraniu początku planu
  /// także data tego tygodnia.
  String _when(_TestEntry entry) => switch (entry) {
    (test: final BlockTest test, :final blockIndex?, index: _) => tr(
      'Tydzień ${plan.firstWeekOf(blockIndex) + test.week - 1}, '
          '${test.day.label.toLowerCase()}',
      'Week ${plan.firstWeekOf(blockIndex) + test.week - 1}, '
          '${test.day.label}',
    ),
    (test: final TestDay test, blockIndex: _, index: _) => formatShortDate(
      test.date,
    ),
    _ => '',
  };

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
        for (final entry in _tests)
          ListTile(
            contentPadding: const EdgeInsets.only(left: 18, right: 4),
            title: Text(
              tr(
                '${_when(entry)} · taper '
                    '${entry.test.taper.label.toLowerCase()}',
                '${_when(entry)} · taper: '
                    '${entry.test.taper.label.toLowerCase()}',
              ),
            ),
            subtitle: TileDescription(
              [
                for (final exercise in entry.test.exercises)
                  if (plan.strengthExerciseNamed(exercise.name) == null)
                    tr(
                      '${exercise.name} (nie ma go w planie)',
                      '${exercise.name} (not in the plan)',
                    )
                  else
                    '${exercise.name} ${exercise.label}',
              ].join(', '),
            ),
            onTap: () => _editTest(entry),
            trailing: IconButton(
              tooltip: tr(
                'Usuń test ${_when(entry)}',
                'Delete the ${_when(entry)} test',
              ),
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => updatePlan(_withoutTest(entry)),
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

  Future<void> _rename() async {
    final result = await showNameDialog(
      context,
      title: tr('Nazwa planu', 'Plan name'),
      nameHint: tr('np. OHP + podciąganie', 'e.g. OHP + pull-ups'),
      descriptionHint: tr('np. Siła na zawody', 'e.g. Strength for a meet'),
      name: plan.name,
      description: plan.description,
    );
    if (result == null) return;
    updatePlan(
      plan.copyWith(name: result.name, description: result.description),
    );
  }

  /// Zamienia plan bez tygodni w plan z blokiem o podanej długości.
  Future<void> _splitIntoWeeks() async {
    final block = plan.blocks.single;
    final result = await showBlockDialog(
      context,
      title: tr('Podziel na tygodnie', 'Split into weeks'),
      block: block,
      action: tr('Podziel', 'Split'),
    );
    if (result == null) return;
    updatePlan(
      plan.withBlock(
        0,
        block.copyWith(
          name: result.name,
          weeks: () => result.weeks,
          isDeload: result.isDeload,
        ),
      ),
    );
  }

  /// Nowy blok na końcu planu, na początek z treningami z ostatniego tygodnia
  /// poprzedniego bloku.
  Future<void> _addBlock() async {
    final base = plan.baseBlockIndex;
    final next = plan.blocks[base].next();
    final lastWeek = plan.firstWeekOf(base) + (next.weeks ?? 1) - 1;
    final result = await showBlockDialog(
      context,
      title: tr('Nowy blok', 'New block'),
      block: next,
      action: tr('Dodaj', 'Add'),
      note: tr(
        'Zacznie się od kopii treningów z tygodnia $lastWeek.',
        'It starts as a copy of the workouts from week $lastWeek.',
      ),
    );
    if (result == null || !mounted) return;
    updatePlan(
      plan.copyWith(
        blocks: plan.blocks.withAdded(
          next.copyWith(
            name: result.name,
            weeks: () => result.weeks,
            isDeload: result.isDeload,
          ),
        ),
      ),
    );
    await _openBlock(plan.blocks.length - 1);
  }

  Future<void> _addDeload() async {
    final deload = plan.blocks[plan.baseBlockIndex].deload();
    updatePlan(plan.copyWith(blocks: plan.blocks.withAdded(deload)));
    await _openBlock(plan.blocks.length - 1);
  }

  void _removeWeeks() {
    final before = plan;
    updatePlan(plan.withoutWeeks());
    showMessage(
      tr('Usunięto podział na tygodnie', 'Removed the split into weeks'),
      action: tr('Cofnij', 'Undo'),
      onAction: () => updatePlan(before),
    );
  }

  Future<void> _openBlock(int index) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlockEditorScreen(draft: draft, index: index),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _blockList() => EditableList<PlanBlock>(
    items: plan.blocks,
    describe: (block) {
      final index = plan.blocks.indexOf(block);
      return (
        label: describeBlock(plan, index),
        title: plan.blockName(index),
        subtitle: block.workouts.isEmpty
            ? tr('Bez treningów', 'No workouts')
            : block.workouts.map((workout) => workout.name).join(' · '),
      );
    },
    duplicate: (block) => block.copyWith(
      name: block.name.isEmpty
          ? ''
          : tr('${block.name} (kopia)', '${block.name} (copy)'),
    ),
    onOpen: _openBlock,
    onChanged: (blocks) => updatePlan(plan.copyWith(blocks: blocks)),
    onRemoved: (left, name) => left.isEmpty
        ? showMessage(
            tr(
              'Plan musi mieć co najmniej jeden blok.',
              'The plan must have at least one block.',
            ),
          )
        : updateAfterRemoval(plan.copyWith(blocks: left), name),
    emptyMessage: '',
    footer: _footer(),
  );

  Widget _footer() => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        if (!plan.hasWeeks)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.only(left: 18, right: 12),
              title: Text(tr('Podziel na tygodnie', 'Split into weeks')),
              subtitle: TileDescription(
                tr(
                  'Bloki po kilka tygodni, deload i zmiany od wybranego '
                      'tygodnia, np. więcej serii od trzeciego.',
                  'Blocks of several weeks, a deload and changes from a chosen '
                      'week, e.g. more sets from the third one.',
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _splitIntoWeeks,
            ),
          ),
        Card(
          child: SwitchListTile(
            contentPadding: const EdgeInsets.only(left: 18, right: 12),
            title: Text(tr('Podpowiedzi asystenta', 'Assistant suggestions')),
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
            value: plan.assistantEnabled,
            onChanged: (value) =>
                updatePlan(plan.copyWith(assistantEnabled: value)),
          ),
        ),
        _testsCard(context),
        if (plan.hasWeeks && plan.blocks.length == 1)
          TextButton(
            onPressed: _removeWeeks,
            child: Text(
              tr('Usuń podział na tygodnie', 'Remove the split into weeks'),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => withMessenger(
    Scaffold(
      appBar: LargeTitleBar(
        title: plan.name,
        actions: [
          CircleButton(
            icon: Icons.edit_outlined,
            tooltip: tr('Zmień nazwę', 'Rename'),
            onPressed: _rename,
          ),
        ],
      ),
      body: plan.hasWeeks
          ? _blockList()
          : workoutList(
              emptyMessage: tr(
                'Plan nie ma jeszcze treningów.',
                'The plan has no workouts yet.',
              ),
              footer: _footer(),
            ),
      bottomNavigationBar: EditorActions(
        children: plan.hasWeeks
            ? [
                EditorAction(
                  icon: Icons.add_rounded,
                  label: tr('Blok', 'Block'),
                  description: tr('Dodaj blok', 'Add a block'),
                  isMain: true,
                  onPressed: _addBlock,
                ),
                EditorAction(
                  icon: Icons.spa_outlined,
                  label: 'Deload',
                  description: tr('Dodaj deload', 'Add a deload'),
                  onPressed: _addDeload,
                ),
              ]
            : [addWorkoutAction],
      ),
    ),
  );
}
