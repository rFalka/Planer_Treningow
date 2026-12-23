import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/app_settings.dart';
import '../domain/exercise.dart';
import '../domain/exercise_blocks.dart';
import '../domain/language.dart';
import '../domain/progress.dart';
import '../domain/todays_workout.dart';
import '../domain/workout.dart';
import '../domain/training_plan.dart';
import '../domain/watch_workout.dart';
import '../domain/workout_variant.dart';
import 'formatting.dart';
import 'session_screen.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'watch_workout_screen.dart';
import 'widgets/day_builder.dart';
import 'widgets/grouped_card.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/lighter_week_note.dart';
import 'widgets/protocol_overview.dart';

/// Podgląd całego treningu przed rozpoczęciem.
class WorkoutPreviewScreen extends StatefulWidget {
  const WorkoutPreviewScreen({
    super.key,
    required this.plan,
    required this.workout,
    required this.history,
  });

  /// Plan, z którego jest [workout]: mówi, czy trwa taper i czy asystent
  /// może zmieniać trening.
  final TrainingPlan plan;
  final Workout workout;
  final HistoryRepository history;

  @override
  State<WorkoutPreviewScreen> createState() => _WorkoutPreviewScreenState();
}

class _WorkoutPreviewScreenState extends State<WorkoutPreviewScreen> {
  /// Historia mówi, czy trwa ulga po przerwie. Bez niej podgląd działa, tylko
  /// bez tej informacji.
  TrainingHistory? _past;

  TrainingPlan get plan => widget.plan;
  Workout get workout => widget.workout;

  @override
  void initState() {
    super.initState();
    widget.history.loadAll().then((workouts) {
      if (mounted) setState(() => _past = TrainingHistory(workouts));
    }, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) => DayBuilder(builder: _build);

  Widget _build(BuildContext context, DateTime now) {
    final settings =
        SettingsScope.maybeOf(context)?.current ?? const AppSettings();
    // Podgląd pokazuje to, co będzie na treningu; trening dostaje plan
    // i sam go zmienia.
    final today = TodaysWorkout.of(
      plan,
      workout,
      now: now,
      settings: settings,
      comeback: _past?.comebackAt(now),
    );
    final shown = today.workout;
    return Scaffold(
      appBar: LargeTitleBar(
        title: workout.name,
        bottom: switch (plan.weekAt(now)) {
          final week? => TitleCaption(
            tr(
              'Tydzień ${week.number} z ${plan.weekCount} · '
                  '${plan.blockName(week.blockIndex)}',
              'Week ${week.number} of ${plan.weekCount} · '
                  '${plan.blockName(week.blockIndex)}',
            ),
          ),
          null => null,
        },
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 0, screenPadding, 24),
        children: [
          if (today.taperPhase case final phase?) TaperNote(phase: phase),
          if (today.variant == WorkoutVariant.deload) const DeloadNote(),
          if (today.variant == WorkoutVariant.lighter)
            if (settings.lighterWeekUntil case final until?)
              LighterWeekNote(until: until),
          if (today.comeback case final comeback?)
            ComebackNote(
              comeback: comeback,
              now: now,
              hasFewerSets: today.hasFewerSets,
            ),
          for (final phase in WorkoutPhase.values)
            if (shown.exercisesIn(phase) case final exercises
                when exercises.isNotEmpty) ...[
              _PhaseTitle(phase, exercises.length),
              ..._blocks(context, phase, exercises),
            ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(screenPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              onPressed: workout.canStart
                  ? () => SessionScreen.start(
                      context,
                      plan,
                      workout,
                      widget.history,
                      replace: true,
                    )
                  : null,
              style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(
                workout.canStart
                    ? tr('Rozpocznij trening', 'Start workout')
                    : tr(
                        'Najpierw dodaj ćwiczenia główne',
                        'Add main exercises first',
                      ),
              ),
            ),
            if (WatchWorkout.isPossibleFor(workout))
              TextButton.icon(
                onPressed: () => WatchWorkoutScreen.open(
                  context,
                  plan: plan,
                  workout: workout,
                  history: widget.history,
                ),
                icon: const Icon(Icons.watch_outlined),
                label: Text(
                  tr(
                    'Mam ten trening w zegarku',
                    'I have this workout on my watch',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Sąsiednie ćwiczenia bez bloku mają wspólną kartę, a każdy blok własną.
  List<Widget> _blocks(
    BuildContext context,
    WorkoutPhase phase,
    List<Exercise> exercises,
  ) {
    final theme = Theme.of(context);
    final cards = <Widget>[];
    var index = 0;
    while (index < exercises.length) {
      final group = exercises[index].group;
      var end = exercises.blockAt(index).end;
      while (group == null &&
          end < exercises.length &&
          exercises[end].group == null) {
        end++;
      }
      cards.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GroupedCard(
            children: [
              if (group != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                  child: Text(
                    group,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: phaseColor(theme.colorScheme, phase),
                    ),
                  ),
                ),
              for (final exercise in exercises.getRange(index, end))
                exercise is EnduranceExercise
                    ? _EnduranceRow(exercise)
                    : _ExerciseRow(exercise),
            ],
          ),
        ),
      );
      index = end;
    }
    return cards;
  }
}

class _PhaseTitle extends StatelessWidget {
  const _PhaseTitle(this.phase, this.count);

  final WorkoutPhase phase;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
      child: Row(
        spacing: 8,
        children: [
          Text(phase.label, style: theme.textTheme.titleLarge),
          Text(
            '$count',
            style: theme.textTheme.titleLarge?.copyWith(
              color: phaseColor(theme.colorScheme, phase),
            ),
          ),
        ],
      ),
    );
  }
}

/// Trening wytrzymałościowy z całym protokołem, bo sama nazwa nic nie mówi.
class _EnduranceRow extends StatelessWidget {
  const _EnduranceRow(this.exercise);

  final EnduranceExercise exercise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                exercise.equipmentLabel,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.tertiary,
                ),
              ),
              Text(exercise.name, style: theme.textTheme.titleLarge),
            ],
          ),
          ProtocolOverview(exercise.protocol),
        ],
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow(this.exercise);

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      // Rozpis zajmuje tyle, ile potrzebuje, ale najwyżej połowę wiersza.
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(exercise.name, style: theme.textTheme.bodyLarge),
                  if (exercise.techniqueName case final technique?)
                    Text(
                      technique,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.tertiary,
                      ),
                    ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
              child: Text(
                exercise.prescriptionParts.map(keepUnits).join(' +\n'),
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
