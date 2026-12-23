import 'package:material_ui/material_ui.dart';

import '../domain/endurance_progress.dart';
import '../domain/heart_rate_analysis.dart';
import '../domain/heart_rate_zones.dart';
import '../domain/language.dart';
import '../domain/stair_machine.dart';
import 'formatting.dart';
import 'theme.dart';
import 'widgets/explanations_card.dart';
import 'widgets/heart_rate_chart.dart';
import 'widgets/heart_rate_comparison_card.dart';
import 'widgets/heart_rate_metrics.dart';
import 'widgets/heart_rate_range_stats.dart';
import 'widgets/heart_rate_summary.dart';
import 'widgets/heart_rate_zones_card.dart';
import 'widgets/interval_heart_rate_cards.dart';
import 'widgets/interval_response_card.dart';
import 'widgets/large_title_bar.dart';

/// Czyje strefy tętna służą do analizy: jak je odczytać i gdzie zmienić.
typedef ZoneSource = ({
  HeartRateZones? Function() read,
  Route<void> Function() edit,
});

/// Pełna analiza tętna z jednego protokołu, dla trenera: wykres z
/// zaznaczaniem, interwały, strefy, dryf, obciążenie i porównanie z innym
/// takim treningiem.
class HeartRateAnalysisScreen extends StatefulWidget {
  const HeartRateAnalysisScreen({
    super.key,
    required this.entry,
    required this.zones,
    required this.history,
    this.machine,
  });

  /// Protokół z dołączonym tętnem.
  final EnduranceEntry entry;
  final ZoneSource zones;

  /// Historia, z której jest [entry]; w niej są treningi do porównania.
  final EnduranceHistory history;

  /// Schody dla wyników bez zapisanej maszyny.
  final StairMachine? machine;

  static Route<void> route(
    EnduranceEntry entry, {
    required ZoneSource zones,
    required EnduranceHistory history,
    StairMachine? machine,
  }) => MaterialPageRoute(
    builder: (_) => HeartRateAnalysisScreen(
      entry: entry,
      zones: zones,
      history: history,
      machine: machine,
    ),
  );

  @override
  State<HeartRateAnalysisScreen> createState() =>
      _HeartRateAnalysisScreenState();
}

class _HeartRateAnalysisScreenState extends State<HeartRateAnalysisScreen> {
  late HeartRateAnalysis _analysis = _analyze(widget.entry)!;

  /// Treningi do porównania i ten, który trener wybrał.
  late final _others = widget.history.comparableTo(widget.entry);
  late HeartRateAnalysis? _other = switch (widget.history.bestComparisonFor(
    widget.entry,
  )) {
    final best? => _analyze(best),
    null => null,
  };
  final _scroll = ScrollController();

  /// Zaznaczony fragment i interwał, jeśli pochodzi z wiersza tabeli.
  TimeRange? _selection;
  IntervalHeartRate? _interval;

  /// Powiększony fragment; `null` pokazuje całość.
  TimeRange? _window;
  bool _showsOther = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  HeartRateAnalysis? _analyze(EnduranceEntry entry) => HeartRateAnalysis.of(
    entry,
    zones: widget.zones.read(),
    machine: widget.machine,
  );

  Future<void> _editZones() async {
    await Navigator.of(context).push(widget.zones.edit());
    if (!mounted) return;
    setState(() {
      _analysis = _analyze(widget.entry)!;
      if (_other case final other?) _other = _analyze(other.entry);
    });
  }

  /// Cały protokół i spadek po nim, jeśli zegarek mierzył dalej.
  late final TimeRange _whole = (
    from: Duration.zero,
    to: _measuredAfter(_analysis),
  );

  static Duration _measuredAfter(HeartRateAnalysis analysis) {
    const longest = Duration(minutes: 3);
    final left = analysis.track.end.difference(analysis.entry.result.endedAt);
    return analysis.length +
        (left.isNegative
            ? Duration.zero
            : left < longest
            ? left
            : longest);
  }

  void _select(TimeRange? range, {IntervalHeartRate? interval}) => setState(() {
    _selection = range;
    _interval = interval;
  });

  /// Zaznacza interwał razem z przerwą po nim i wraca na górę, do wykresu.
  void _selectInterval(IntervalHeartRate interval) {
    _window = null;
    _select((
      from: interval.start,
      to: interval.end + (interval.recovery ?? Duration.zero),
    ), interval: interval);
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = widget.entry;
    final intervals = _analysis.intervals;
    final gap = const SizedBox(height: 12);
    return Scaffold(
      appBar: LargeTitleBar(
        title: entry.exercise.name,
        bottom: TitleCaption(
          [
            formatDateTime(entry.date),
            entry.exercise.equipmentLabel,
          ].join(' · '),
        ),
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              [
                tr(
                  'Plan: ${entry.exercise.goal}',
                  'Plan: ${entry.exercise.goal}',
                ),
                keepItems(entry.result.summary),
                if (_analysis.missingShare >= 0.05) describeMissing(_analysis),
              ].join('\n'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          _chartCard(theme),
          gap,
          MetricsCard(heartRateMetrics(_analysis)),
          if (intervals.length > 1) ...[
            gap,
            IntervalTableCard(_analysis, onSelected: _selectInterval),
            gap,
            if (IntervalResponseCard.fits(_analysis)) ...[
              IntervalResponseCard(_analysis),
              gap,
            ],
            IntervalOverlayCard(_analysis),
          ],
          gap,
          HeartRateZonesCard(_analysis, onEdit: _editZones),
          if (_other case final other?) ...[
            gap,
            HeartRateComparisonCard(
              current: _analysis,
              other: other,
              choices: _others,
              onChosen: (entry) => setState(() => _other = _analyze(entry)),
            ),
          ],
          gap,
          ExplanationsCard(heartRateExplanations),
        ],
      ),
    );
  }

  Widget _chartCard(ThemeData theme) {
    final colors = theme.colorScheme;
    final other = _other;
    final window = _window ?? _whole;
    final isOverlaid = other != null && _showsOther;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            HeartRateChart(
              height: 270,
              lines: [
                if (isOverlaid)
                  (
                    beats: other.beatsBetween(
                      Duration.zero,
                      _measuredAfter(other),
                    ),
                    color: colors.outline,
                    width: 1.5,
                  ),
                (
                  beats: _analysis.beatsBetween(_whole.from, _whole.to),
                  color: colors.tertiary,
                  width: 2,
                ),
              ],
              window: window,
              zones: _analysis.zones,
              bands: intervalBands(_analysis),
              selection: _selection,
              onSelected: _select,
              describe: (moment) => [
                describeMoment(_analysis, moment),
                if (isOverlaid)
                  [
                    formatShortDate(other.entry.date),
                    describeMoment(other, moment),
                  ].join(': '),
              ].join('\n'),
              semanticsLabel: describeHeartRate(_analysis),
            ),
            HeartRateRangeStats(
              analysis: _analysis,
              range: _selection ?? _window,
              interval: _interval,
            ),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: _selection == null
                      ? null
                      : () => setState(() {
                          _window = _selection;
                          _selection = null;
                        }),
                  icon: const Icon(Icons.zoom_in_rounded),
                  label: Text(tr('Przybliż', 'Zoom in')),
                ),
                TextButton.icon(
                  onPressed: _selection == null && _window == null
                      ? null
                      : () {
                          _window = null;
                          _select(null);
                        },
                  icon: const Icon(Icons.fit_screen_rounded),
                  label: Text(tr('Cały wykres', 'Whole chart')),
                ),
              ],
            ),
            if (other != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  tr('Nałóż inny trening', 'Overlay another workout'),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: ChartKey(
                    color: colors.outline,
                    label: describeWorkout(other.entry),
                  ),
                ),
                value: _showsOther,
                onChanged: (value) => setState(() => _showsOther = value),
              ),
          ],
        ),
      ),
    );
  }
}
