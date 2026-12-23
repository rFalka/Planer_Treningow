import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import '../domain/app_settings.dart';
import '../domain/completed_workout.dart';
import '../domain/errors.dart';
import '../domain/language.dart';
import '../domain/progress.dart';
import '../domain/test_prediction.dart';
import '../domain/training_plan.dart';
import 'exercise_progress_screen.dart';
import 'formatting.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/async_content.dart';
import 'widgets/completed_workout_card.dart';
import 'widgets/confirm_dialog.dart';
import 'widgets/damage_notice.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/progress_views.dart';
import 'widgets/segmented_pills.dart';

/// Ukończone treningi i postępy w poszczególnych ćwiczeniach.
class ProgressTab extends StatefulWidget {
  const ProgressTab({super.key, required this.history, this.plans});

  final HistoryRepository history;

  /// Plany z datami testu; z nich ekran ćwiczenia bierze prognozę na
  /// najbliższy test.
  final PlanRepository? plans;

  @override
  State<ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends State<ProgressTab> {
  /// 0: treningi, 1: ćwiczenia, 2: masa ciała.
  int _view = 0;

  /// Zmiana wczytuje historię od nowa, np. po usunięciu treningu.
  int _version = 0;

  Future<void> _delete(CompletedWorkout workout) async {
    final confirmed = await confirm(
      context,
      title: tr('Usunąć trening?', 'Delete the workout?'),
      message: tr(
        '„${workout.workoutName}” z ${formatDateTime(workout.startedAt)} '
            'zniknie z historii i z wykresów ćwiczeń.',
        '“${workout.workoutName}” from '
            '${formatDateTime(workout.startedAt)} will disappear from '
            'the history and the exercise charts.',
      ),
      action: tr('Usuń', 'Delete'),
      cancel: tr('Anuluj', 'Cancel'),
    );
    if (!confirmed) return;
    try {
      await widget.history.remove(workout);
    } on AppException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
      return;
    }
    if (mounted) setState(() => _version++);
  }

  Future<void> _open(ExerciseSummary? summary, TrainingHistory past) async {
    if (summary == null) return;
    final model =
        (SettingsScope.maybeOf(context)?.current ?? const AppSettings())
            .experimentalModel;
    TestOutlook? outlook;
    try {
      final plans = await widget.plans?.loadAll() ?? const <TrainingPlan>[];
      outlook = TestOutlook.find(summary.name, plans, past, model, clock.now());
    } on AppException {
      // Bez planów ekran ćwiczenia działa, tylko bez prognozy na test.
    }
    if (!mounted) return;
    await Navigator.of(context)
        .push(ExerciseProgressScreen.route(summary, outlook: outlook));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LargeTitleBar(
        title: tr('Postępy', 'Progress'),
        canGoBack: false,
        bottom: _ViewTabs(
          selected: _view,
          onSelected: (view) => setState(() => _view = view),
        ),
      ),
      body: AsyncContent<List<CompletedWorkout>>(
        version: _version,
        load: widget.history.loadAll,
        builder: (context, workouts) {
          final past = TrainingHistory(workouts);
          final content = workouts.isEmpty
              ? const _NoHistory()
              : switch (_view) {
                  0 => _WorkoutList(
                    workouts: workouts,
                    onDelete: _delete,
                    onExercise: (log) =>
                        _open(past.exerciseNamed(log.exerciseName), past),
                  ),
                  1 => ExerciseSummaryList(
                    exercises: past.exercises,
                    onOpen: (summary) => _open(summary, past),
                  ),
                  _ => BodyWeightView(past.bodyWeights),
                };
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  screenPadding,
                  8,
                  screenPadding,
                  0,
                ),
                child: DamageNotice(
                  source: widget.history,
                  describe: (count) => countOf(
                    count,
                    tr('trening', 'workout'),
                    tr('treningi', 'workouts'),
                    tr('treningów', 'workouts'),
                  ),
                ),
              ),
              Expanded(child: content),
            ],
          );
        },
      ),
    );
  }
}

class _ViewTabs extends StatelessWidget implements PreferredSizeWidget {
  const _ViewTabs({required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 4),
    child: SegmentedPills(
      labels: [
        tr('Treningi', 'Workouts'),
        tr('Ćwiczenia', 'Exercises'),
        tr('Masa ciała', 'Body weight'),
      ],
      selected: selected,
      onSelected: onSelected,
    ),
  );
}

class _NoHistory extends StatelessWidget {
  const _NoHistory();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Icon(Icons.show_chart_rounded, size: 52, color: muted),
            Text(
              tr(
                'Tu pojawią się ukończone treningi i postępy w ćwiczeniach.',
                'Finished workouts and exercise progress will appear here.',
              ),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutList extends StatelessWidget {
  const _WorkoutList({
    required this.workouts,
    required this.onDelete,
    required this.onExercise,
  });

  final List<CompletedWorkout> workouts;
  final ValueChanged<CompletedWorkout> onDelete;
  final ValueChanged<ExerciseLog> onExercise;

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: progressListPadding,
    itemCount: workouts.length,
    separatorBuilder: (_, _) => const SizedBox(height: 10),
    itemBuilder: (_, index) => CompletedWorkoutCard(
      // Po usunięciu treningu rozwinięty zostaje ten sam, a nie ten, który
      // wskoczył na jego miejsce.
      key: ValueKey(workouts[index].startedAt),
      workouts[index],
      onDelete: () => onDelete(workouts[index]),
      onExercise: onExercise,
    ),
  );
}
