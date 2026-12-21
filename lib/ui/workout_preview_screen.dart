import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/exercise.dart';
import '../domain/exercise_blocks.dart';
import '../domain/lighter_week.dart';
import '../domain/strength_test.dart';
import '../domain/taper.dart';
import '../domain/workout.dart';
import 'session_screen.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/grouped_card.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/lighter_week_note.dart';

/// Podgląd całego treningu przed rozpoczęciem.
class WorkoutPreviewScreen extends StatelessWidget {
  const WorkoutPreviewScreen({
    super.key,
    required this.workout,
    required this.history,
    this.assistantEnabled = true,
    this.fromTrainer = false,
    this.taper,
  });

  final Workout workout;
  final HistoryRepository history;

  /// Czy plan pozwala asystentowi podpowiadać zmiany.
  final bool assistantEnabled;

  /// Czy plan pochodzi od trenera; lżejszy tydzień go nie zmienia.
  final bool fromTrainer;

  /// Faza przygotowania do testu z planu; taper zmienia trening niezależnie
  /// od asystenta.
  final TaperPhase? taper;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.maybeOf(context)?.current;
    final taperPhase = switch (taper) {
      final phase? when Taper.variantFor(phase) != null => phase,
      _ => null,
    };
    final lighterUntil =
        taperPhase == null &&
            assistantEnabled &&
            !fromTrainer &&
            (settings?.isLighterWeek(clock.now()) ?? false)
        ? settings!.lighterWeekUntil
        : null;
    // Podgląd pokazuje to, co będzie na treningu; trening dostaje plan
    // i sam go zmienia.
    final shown = taperPhase != null
        ? Taper.apply(workout, taperPhase)
        : lighterUntil != null
        ? LighterWeek.apply(workout)
        : workout;
    return Scaffold(
      appBar: LargeTitleBar(title: workout.name),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 0, screenPadding, 24),
        children: [
          if (taperPhase != null) TaperNote(phase: taperPhase),
          if (lighterUntil != null) LighterWeekNote(until: lighterUntil),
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
        child: FilledButton.icon(
          onPressed: workout.canStart
              ? () => Navigator.of(context).pushReplacement(
                  SessionScreen.route(
                    workout,
                    history,
                    assistantEnabled: assistantEnabled,
                    fromTrainer: fromTrainer,
                    settings: SettingsScope.read(context),
                    taper: taper,
                  ),
                )
              : null,
          style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(
            workout.canStart
                ? 'Rozpocznij trening'
                : 'Najpierw dodaj ćwiczenia główne',
          ),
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
                _ExerciseRow(exercise),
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

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow(this.exercise);

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            flex: 3,
            child: Text(exercise.name, style: theme.textTheme.bodyLarge),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '${exercise.sets} × ${exercise.target}',
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
