import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/app_settings.dart';
import '../domain/formatting.dart';
import '../domain/progress.dart';
import '../domain/strength_model.dart';
import '../domain/test_prediction.dart';
import 'formatting.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/completed_workout_details.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/model_comparison_card.dart';
import 'widgets/progress_chart.dart';
import 'widgets/segmented_pills.dart';
import 'widgets/stat_tile.dart';

/// Co pokazuje wykres ćwiczenia.
enum _Metric {
  heaviest('Największy ciężar'),
  oneRepMax('Szacowany 1RM');

  const _Metric(this.label);

  final String label;
}

/// Historia jednego ćwiczenia: wykres i wszystkie treningi, od najnowszego.
class ExerciseProgressScreen extends StatefulWidget {
  const ExerciseProgressScreen({
    super.key,
    required this.summary,
    this.outlook,
  });

  final ExerciseSummary summary;

  /// Najbliższy test ćwiczenia z prognozą; `null`, gdy żaden go nie
  /// obejmuje.
  final TestOutlook? outlook;

  static Route<void> route(ExerciseSummary summary, {TestOutlook? outlook}) =>
      MaterialPageRoute(
        builder: (_) =>
            ExerciseProgressScreen(summary: summary, outlook: outlook),
      );

  @override
  State<ExerciseProgressScreen> createState() => _ExerciseProgressScreenState();
}

class _ExerciseProgressScreenState extends State<ExerciseProgressScreen> {
  _Metric _metric = _Metric.heaviest;

  ExerciseSummary get _summary => widget.summary;

  @override
  Widget build(BuildContext context) {
    final settings =
        SettingsScope.maybeOf(context)?.current ?? const AppSettings();
    final entries = _summary.entries;
    final samples = StrengthSample.fromSummary(_summary);
    final hasOneRepMax = samples.isNotEmpty;
    final comparison = ModelComparison.of(
      samples,
      experimental: settings.experimentalModel,
    );
    return Scaffold(
      appBar: LargeTitleBar(title: _summary.name),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          if (widget.outlook case final outlook?) _TestOutlookCard(outlook),
          if (_summary.hasWeights) ...[
            if (hasOneRepMax)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SegmentedPills(
                  labels: [for (final metric in _Metric.values) metric.label],
                  selected: _metric.index,
                  onSelected: (index) =>
                      setState(() => _metric = _Metric.values[index]),
                ),
              ),
            if (_metric == _Metric.oneRepMax && hasOneRepMax)
              switch (settings.estimateMethod) {
                EstimateMethod.classic => _ClassicCard(
                  entries: entries,
                  samples: samples,
                ),
                EstimateMethod.experimental => _ExperimentalCard(
                  entries: entries,
                  analysis: settings.experimentalModel.analyze(samples)!,
                  correction: settings.reserveCorrection,
                ),
              }
            else
              _HeaviestCard(entries: entries),
            if (_metric == _Metric.oneRepMax && comparison != null) ...[
              const SizedBox(height: 12),
              ModelComparisonCard(
                comparison: comparison,
                scope: 'w tym ćwiczeniu',
              ),
            ],
            const SizedBox(height: 24),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              'Treningi',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          for (final entry in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _EntryCard(entry),
            ),
        ],
      ),
    );
  }
}

/// Karta z wykresem, dwoma liczbami nad nim i objaśnieniami pod nim.
class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.tiles,
    required this.chart,
    required this.notes,
  });

  final List<StatTile> tiles;
  final ProgressChart chart;
  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Row(children: [for (final tile in tiles) Expanded(child: tile)]),
            chart,
            for (final note in notes) Text(note, style: muted),
          ],
        ),
      ),
    );
  }
}

const _bodyweightNote = 'Ciężar to masa ciała z dnia treningu plus obciążenie.';

/// Szacunek podaje się do 0,1 kg.
String _estimate(double value) =>
    '${formatWeight((value * 10).round() / 10)} kg';

class _HeaviestCard extends StatelessWidget {
  const _HeaviestCard({required this.entries});

  /// Od najnowszego.
  final List<ExerciseEntry> entries;

  @override
  Widget build(BuildContext context) {
    final points = [
      for (final entry in entries.reversed)
        if (entry.heaviestKg case final value?)
          (date: entry.date, value: value),
    ];
    final best = points.reduce((a, b) => b.value > a.value ? b : a);
    String describe(double value) => '${formatWeight(value)} kg';
    return _ChartCard(
      tiles: [
        StatTile(
          label: 'Ostatnio · ${formatShortDate(points.last.date)}',
          value: describe(points.last.value),
        ),
        StatTile(
          label: 'Najlepiej · ${formatShortDate(best.date)}',
          value: describe(best.value),
        ),
      ],
      chart: ProgressChart(points: points, describe: describe),
      notes: [if (entries.first.usesBodyweight) _bodyweightNote],
    );
  }
}

String? _reliefNote(List<ExerciseEntry> entries) =>
    entries.any((entry) => entry.log.isRelieved)
    ? 'Bez treningów z ulgą po przerwie, bo zaniżałyby szacunek.'
    : null;

class _ClassicCard extends StatelessWidget {
  const _ClassicCard({required this.entries, required this.samples});

  final List<ExerciseEntry> entries;
  final List<StrengthSample> samples;

  @override
  Widget build(BuildContext context) {
    final points = [
      for (final estimate in const ClassicModel().estimates(samples))
        (date: estimate.date, value: estimate.kilograms),
    ];
    final best = points.reduce((a, b) => b.value > a.value ? b : a);
    return _ChartCard(
      tiles: [
        StatTile(
          label: 'Ostatnio · ${formatShortDate(points.last.date)}',
          value: _estimate(points.last.value),
        ),
        StatTile(
          label: 'Najlepiej · ${formatShortDate(best.date)}',
          value: _estimate(best.value),
        ),
      ],
      chart: ProgressChart(points: points, describe: _estimate),
      notes: [
        if (entries.first.usesBodyweight) _bodyweightNote,
        ?_reliefNote(entries),
        'Wzór Epleya z doliczonym RIR: '
            'ciężar × (1 + (powt. + RIR) / 30), z najlepszej serii.',
      ],
    );
  }
}

class _ExperimentalCard extends StatelessWidget {
  const _ExperimentalCard({
    required this.entries,
    required this.analysis,
    required this.correction,
  });

  final List<ExerciseEntry> entries;
  final StrengthAnalysis analysis;
  final double correction;

  String get _curveNote {
    final curve = analysis.curve;
    final k = formatWeight((curve.k * 10).round() / 10);
    return curve.isPersonal
        ? 'Krzywa: k = $k z Twoich treningów o różnych ciężarach '
              '(${countOf(curve.pairs, 'para', 'pary', 'par')}).'
        : 'Krzywa: k = $k, wartość startowa. Treningi w odstępie do 10 dni '
              'z ciężarami różniącymi się o co najmniej 5% pozwolą dopasować '
              'ją do Ciebie.';
  }

  @override
  Widget build(BuildContext context) {
    final estimates = analysis.estimates;
    final latest = analysis.latest;
    String range(OneRepMaxEstimate estimate) =>
        '${formatWeight(estimate.lowKg!.roundToDouble())}–'
        '${formatWeight(estimate.highKg!.roundToDouble())} kg';
    return _ChartCard(
      tiles: [
        StatTile(
          label: 'Ostatnio · ${formatShortDate(latest.date)}',
          value: _estimate(latest.kilograms),
        ),
        StatTile(label: 'Przedział 80%', value: range(latest)),
      ],
      chart: ProgressChart(
        points: [
          for (final estimate in estimates)
            (date: estimate.date, value: estimate.kilograms),
        ],
        ranges: [
          for (final estimate in estimates)
            (low: estimate.lowKg!, high: estimate.highKg!),
        ],
        describe: _estimate,
      ),
      notes: [
        if (entries.first.usesBodyweight) _bodyweightNote,
        ?_reliefNote(entries),
        analysis.quality.description,
        _curveNote,
        'Pasmo to przedział, w którym 1RM jest z ok. 80% pewnością. '
            'Do wpisanego RIR model dolicza '
            '${correction == 0 ? '0' : '+${formatWeight(correction)}'} '
            'powt.',
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(this.entry);

  final ExerciseEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final planned = entry.log.exercise;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(
              '${formatShortDate(entry.date)} · ${entry.workoutName}',
              style: theme.textTheme.titleMedium,
            ),
            if (planned != null)
              Text(
                [
                  'Plan: ${planned.sets} × ${planned.target}',
                  if (entry.log.relief case final relief?)
                    'ulga po przerwie −${formatPercent(relief)}%',
                  if (entry.usesBodyweight)
                    if (entry.bodyWeightKg case final body?)
                      'masa ciała ${formatWeight(body)} kg',
                ].join(' · '),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 2),
            ExerciseLogLines(entry.log),
          ],
        ),
      ),
    );
  }
}

/// Najbliższy test ćwiczenia: data, rodzaj i prognoza z kierunkiem.
class _TestOutlookCard extends StatelessWidget {
  const _TestOutlookCard(this.outlook);

  final TestOutlook outlook;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final prediction = outlook.prediction;
    final days = outlook.test.daysUntil(clock.now());
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                spacing: 8,
                children: [
                  Icon(Icons.flag_outlined, color: colors.primary, size: 22),
                  Expanded(
                    child: Text(
                      'Test ${outlook.tested.label} · '
                      '${formatShortDate(outlook.test.date)}'
                      ' (${formatDaysLeft(days)})',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              if (prediction == null)
                Text(
                  'Za mało treningów na prognozę.',
                  style: theme.textTheme.bodyMedium,
                )
              else ...[
                Text(
                  'Prognoza na dzień testu: ${prediction.valueText}',
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  [
                    if (prediction.direction case final direction?)
                      'Szacunek w ostatnich 3 tygodniach: ${direction.label}.',
                    'Zmiany do ok. 4% to szum dnia; w nawiasie przedział 80%.',
                  ].join(' '),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
