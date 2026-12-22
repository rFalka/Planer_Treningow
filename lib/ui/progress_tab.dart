import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import '../domain/app_settings.dart';
import '../domain/completed_workout.dart';
import '../domain/errors.dart';
import '../domain/formatting.dart';
import '../domain/language.dart';
import '../domain/progress.dart';
import '../domain/strength_model.dart';
import '../domain/test_prediction.dart';
import '../domain/workout.dart';
import 'exercise_progress_screen.dart';
import 'formatting.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/async_content.dart';
import 'widgets/completed_workout_details.dart';
import 'widgets/confirm_dialog.dart';
import 'widgets/damage_notice.dart';
import 'widgets/grouped_card.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/model_comparison_card.dart';
import 'widgets/progress_chart.dart';
import 'widgets/segmented_pills.dart';
import 'widgets/stat_tile.dart';
import 'widgets/tile_description.dart';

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
                  1 => _ExerciseList(
                    exercises: past.exercises,
                    onOpen: (summary) => _open(summary, past),
                  ),
                  _ => _BodyWeightView(past.bodyWeights),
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

const _listPadding = EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24);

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
    padding: _listPadding,
    itemCount: workouts.length,
    separatorBuilder: (_, _) => const SizedBox(height: 10),
    itemBuilder: (_, index) => _WorkoutCard(
      // Po usunięciu treningu rozwinięty zostaje ten sam, a nie ten, który
      // wskoczył na jego miejsce.
      key: ValueKey(workouts[index].startedAt),
      workouts[index],
      onDelete: () => onDelete(workouts[index]),
      onExercise: onExercise,
    ),
  );
}

/// Ukończony trening; dotknięcie rozwija wyniki.
class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard(
    this.workout, {
    super.key,
    required this.onDelete,
    required this.onExercise,
  });

  final CompletedWorkout workout;
  final VoidCallback onDelete;
  final ValueChanged<ExerciseLog> onExercise;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        title: Text(
          workout.workoutName,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        subtitle: TileDescription(
          tr(
            '${formatDateTime(workout.startedAt)}\n'
                'Serie: ${workout.totalSets} · '
                'Czas: ${formatDuration(workout.duration)}',
            '${formatDateTime(workout.startedAt)}\nSets: '
                '${workout.totalSets} · Time: '
                '${formatDuration(workout.duration)}',
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
        children: [
          CompletedWorkoutDetails(workout, onExercise: onExercise),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onDelete,
              style: TextButton.styleFrom(foregroundColor: colors.error),
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(tr('Usuń trening', 'Delete workout')),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseList extends StatelessWidget {
  const _ExerciseList({required this.exercises, required this.onOpen});

  final List<ExerciseSummary> exercises;
  final ValueChanged<ExerciseSummary> onOpen;

  static String _describe(ExerciseSummary summary) {
    final latest = summary.latest;
    return [
      tr(
        'Ostatnio ${formatShortDate(latest.date)}',
        'Last ${formatShortDate(latest.date)}',
      ),
      if (latest.heaviestKg case final heaviest?)
        noBreak(
          tr(
            'do ${formatWeight(heaviest)} kg',
            'up to ${formatWeight(heaviest)} kg',
          ),
        ),
      noBreak(
        countOf(
          summary.entries.length,
          tr('trening', 'workout'),
          tr('treningi', 'workouts'),
          tr('treningów', 'workouts'),
        ),
      ),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final settings =
        SettingsScope.maybeOf(context)?.current ?? const AppSettings();
    final comparison = ModelComparison.combine([
      for (final summary in exercises)
        ModelComparison.measure(
          StrengthSample.fromSummary(summary),
          experimental: settings.experimentalModel,
        ),
    ]);
    final offset = comparison == null ? 0 : 1;
    return ListView.separated(
      padding: _listPadding,
      itemCount: exercises.length + offset,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (comparison != null && index == 0) {
          return ModelComparisonCard(
            comparison: comparison,
            scope: tr('we wszystkich ćwiczeniach', 'across all exercises'),
          );
        }
        final summary = exercises[index - offset];
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
            title: Text(
              summary.name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: TileDescription(_describe(summary)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => onOpen(summary),
          ),
        );
      },
    );
  }
}

/// Przebieg masy ciała wpisywanej przed treningami z ćwiczeniami z masą
/// ciała.
class _BodyWeightView extends StatelessWidget {
  const _BodyWeightView(this.entries);

  /// Od najnowszego.
  final List<({DateTime date, double kilograms})> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            tr(
              'Masę ciała wpisuje się na początku treningu z ćwiczeniem '
                  'z masą ciała, np. z podciąganiem.',
              'You enter body weight at the start of a workout with a '
                  'body-weight exercise, e.g. pull-ups.',
            ),
            textAlign: TextAlign.center,
            style: muted,
          ),
        ),
      );
    }
    final latest = entries.first;
    final first = entries.last;
    final change = latest.kilograms - first.kilograms;
    final sign = change > 0
        ? '+'
        : change < 0
        ? '−'
        : '';
    return ListView(
      padding: _listPadding,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        label: tr(
                          'Ostatnio · ${formatShortDate(latest.date)}',
                          'Latest · ${formatShortDate(latest.date)}',
                        ),
                        value: '${formatWeight(latest.kilograms)} kg',
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        label: tr(
                          'Zmiana od ${formatShortDate(first.date)}',
                          'Change since ${formatShortDate(first.date)}',
                        ),
                        value: '$sign${formatWeight(change.abs())} kg',
                      ),
                    ),
                  ],
                ),
                ProgressChart(
                  points: [
                    for (final entry in entries.reversed)
                      (date: entry.date, value: entry.kilograms),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        GroupedCard(
          children: [
            for (final entry in entries)
              ListTile(
                title: Text(formatDateTime(entry.date)),
                trailing: Text(
                  '${formatWeight(entry.kilograms)} kg',
                  style: theme.textTheme.titleMedium,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
