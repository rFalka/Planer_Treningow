import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import '../domain/app_settings.dart';
import '../domain/completed_workout.dart';
import '../domain/endurance_progress.dart';
import '../domain/errors.dart';
import '../domain/exercise.dart';
import '../domain/heart_rate_zones.dart';
import '../domain/language.dart';
import '../domain/progress.dart';
import '../domain/stair_machine.dart';
import '../domain/test_prediction.dart';
import '../domain/training_plan.dart';
import 'endurance_progress_screen.dart';
import 'exercise_progress_screen.dart';
import 'formatting.dart';
import 'heart_rate_analysis_screen.dart';
import 'heart_rate_screen.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/async_content.dart';
import 'widgets/completed_workout_card.dart';
import 'widgets/confirm_dialog.dart';
import 'widgets/damage_notice.dart';
import 'widgets/endurance_view.dart';
import 'widgets/heart_rate_sheet.dart';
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
  _View _view = _View.workouts;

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

  Future<void> _attach(CompletedWorkout workout) async {
    final changed = await editWorkoutHeartRate(
      context,
      workout,
      widget.history,
    );
    if (changed != null && mounted) setState(() => _version++);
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

  /// Protokół wytrzymałościowy ma własny ekran z innym wykresem.
  void _openLog(ExerciseLog log, TrainingHistory past, EnduranceHistory runs) {
    if (log.exercise case final EnduranceExercise exercise) {
      return _openSeries(runs.seriesOf(exercise), runs);
    }
    unawaited(_open(past.exerciseNamed(log.exerciseName), past));
  }

  void _openSeries(EnduranceSeries? series, EnduranceHistory history) {
    if (series == null) return;
    unawaited(
      Navigator.of(context).push(
        EnduranceProgressScreen.route(
          series,
          machine: _machine,
          onHeartRate: _heartRateIn(history),
        ),
      ),
    );
  }

  StairMachine? get _machine =>
      SettingsScope.maybeOf(context)?.current.stairMachine;

  HeartRateZones? get _zones =>
      SettingsScope.maybeOf(context)?.current.heartRateZones;

  /// Pełna analiza jest dla trenera, a zwykły ćwiczący ma skrót.
  bool get _showsAnalysis =>
      SettingsScope.maybeOf(context)?.current.showsClients ?? false;

  ValueChanged<EnduranceEntry>? _heartRateIn(EnduranceHistory history) =>
      _showsAnalysis
      ? (entry) => Navigator.of(context).push(
          HeartRateAnalysisScreen.route(
            entry,
            history: history,
            machine: _machine,
            zones: (
              read: () => _zones,
              edit: () => HeartRateScreen.own(context),
            ),
          ),
        )
      : null;

  @override
  Widget build(BuildContext context) => AsyncContent<List<CompletedWorkout>>(
    version: _version,
    load: widget.history.loadAll,
    frame: (status) => _page(_View.withoutEndurance, _view, status),
    builder: (context, workouts) {
      final past = TrainingHistory(workouts);
      final endurance = EnduranceHistory(workouts);
      return _page(
        endurance.isEmpty ? _View.withoutEndurance : _View.values,
        _view,
        Column(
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
            Expanded(
              child: workouts.isEmpty
                  ? const _NoHistory()
                  : switch (_view) {
                      _View.workouts => _WorkoutList(
                        workouts: workouts,
                        onDelete: _delete,
                        onAttach: _attach,
                        onExercise: (log) => _openLog(log, past, endurance),
                        onHeartRate: _heartRateIn(endurance),
                      ),
                      _View.exercises => ExerciseSummaryList(
                        exercises: past.exercises,
                        onOpen: (summary) => _open(summary, past),
                      ),
                      _View.endurance => EnduranceView(
                        history: endurance,
                        onOpen: (series) => _openSeries(series, endurance),
                        machine: _machine,
                        showsLoad: _showsAnalysis,
                        zones: _zones,
                      ),
                      _View.bodyWeight => BodyWeightView(past.bodyWeights),
                    },
            ),
          ],
        ),
      );
    },
  );

  Widget _page(List<_View> views, _View selected, Widget body) => Scaffold(
    appBar: LargeTitleBar(
      title: tr('Postępy', 'Progress'),
      canGoBack: false,
      bottom: _ViewTabs(
        views: views,
        selected: selected,
        onSelected: (view) => setState(() => _view = view),
      ),
    ),
    body: body,
  );
}

/// Widoki zakładki. Wytrzymałość widać dopiero po pierwszym protokole.
enum _View {
  workouts,
  exercises,
  endurance,
  bodyWeight;

  static const withoutEndurance = [workouts, exercises, bodyWeight];

  String get label => switch (this) {
    workouts => tr('Treningi', 'Workouts'),
    exercises => tr('Ćwiczenia', 'Exercises'),
    endurance => tr('Wytrzymałość', 'Endurance'),
    bodyWeight => tr('Masa ciała', 'Body weight'),
  };
}

class _ViewTabs extends StatelessWidget implements PreferredSizeWidget {
  const _ViewTabs({
    required this.views,
    required this.selected,
    required this.onSelected,
  });

  final List<_View> views;
  final _View selected;
  final ValueChanged<_View> onSelected;

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 4),
    child: SegmentedPills(
      labels: [for (final view in views) view.label],
      selected: views.indexOf(selected),
      onSelected: (index) => onSelected(views[index]),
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
    required this.onAttach,
    required this.onExercise,
    required this.onHeartRate,
  });

  final List<CompletedWorkout> workouts;
  final ValueChanged<CompletedWorkout> onDelete;
  final ValueChanged<CompletedWorkout> onAttach;
  final ValueChanged<ExerciseLog> onExercise;
  final ValueChanged<EnduranceEntry>? onHeartRate;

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
      onAttach: () => onAttach(workouts[index]),
      onExercise: onExercise,
      onHeartRate: onHeartRate,
    ),
  );
}
