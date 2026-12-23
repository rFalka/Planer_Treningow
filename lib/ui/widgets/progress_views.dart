import 'package:material_ui/material_ui.dart';

import '../../domain/app_settings.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/progress.dart';
import '../../domain/strength_model.dart';
import '../formatting.dart';
import '../settings_controller.dart';
import '../theme.dart';
import 'grouped_card.dart';
import 'model_comparison_card.dart';
import 'progress_chart.dart';
import 'stat_tile.dart';
import 'tile_description.dart';

// Widoki postępów wspólne dla zakładki Postępy i ekranu podopiecznego.

/// Marginesy list z postępami.
const progressListPadding = EdgeInsets.fromLTRB(
  screenPadding,
  8,
  screenPadding,
  24,
);

/// Ćwiczenia z historii, od ostatnio robionego, a nad nimi trafność modeli
/// 1RM. Treningi wytrzymałościowe mają osobny widok.
class ExerciseSummaryList extends StatelessWidget {
  ExerciseSummaryList({
    super.key,
    required List<ExerciseSummary> exercises,
    required this.onOpen,
  }) : exercises = [
         for (final summary in exercises)
           if (summary.endurance == null) summary,
       ];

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
    if (exercises.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            tr(
              'Tu pojawią się ćwiczenia siłowe.',
              'Strength exercises will appear here.',
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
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
      padding: progressListPadding,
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
class BodyWeightView extends StatelessWidget {
  const BodyWeightView(this.entries, {super.key});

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
      padding: progressListPadding,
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
