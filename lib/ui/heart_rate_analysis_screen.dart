import 'package:material_ui/material_ui.dart';

import '../domain/endurance_equipment.dart';
import '../domain/endurance_progress.dart';
import '../domain/formatting.dart';
import '../domain/heart_rate_analysis.dart';
import '../domain/heart_rate_track.dart';
import '../domain/heart_rate_zones.dart';
import '../domain/language.dart';
import '../domain/stair_machine.dart';
import 'formatting.dart';
import 'theme.dart';
import 'widgets/grouped_card.dart';
import 'widgets/heart_rate_chart.dart';
import 'widgets/heart_rate_comparison_card.dart';
import 'widgets/heart_rate_summary.dart';
import 'widgets/heart_rate_zones_card.dart';
import 'widgets/interval_heart_rate_cards.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/stat_tile.dart';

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
          _MetricsCard(_analysis),
          if (intervals.length > 1) ...[
            gap,
            IntervalTableCard(_analysis, onSelected: _selectInterval),
            gap,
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
          const _Explanations(),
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
            _RangeStats(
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

/// Liczby dla zaznaczonego fragmentu, a bez niego dla całego protokołu.
class _RangeStats extends StatelessWidget {
  const _RangeStats({required this.analysis, this.range, this.interval});

  final HeartRateAnalysis analysis;
  final TimeRange? range;

  /// Interwał, który obejmuje [range], razem z przerwą po nim.
  final IntervalHeartRate? interval;

  String get _title => switch (interval) {
    final interval? => tr(
      'Interwał ${interval.number}',
      'Interval ${interval.number}',
    ),
    null when range == null => tr('Cały protokół', 'Whole protocol'),
    null => tr('Zaznaczenie', 'Selection'),
  };

  String _describe(HeartRateRange numbers, Duration length) =>
      switch (interval) {
        IntervalHeartRate(:final end, recovery: _?) => tr(
          'Wysiłek do ${formatClock(end)}, potem przerwa.',
          'Work until ${formatClock(end)}, then the recovery.',
        ),
        _ when range == null => tr(
          'Przeciągnij w bok, żeby zaznaczyć fragment.',
          'Drag sideways to select a part.',
        ),
        _ => _describePace(numbers.change, length),
      };

  /// Np. „Tętno rośnie średnio o 6 na minutę”.
  static String _describePace(int change, Duration length) {
    final tenths = (change / length.inSeconds * 600).round().abs();
    final size = formatNumber(tenths / 10);
    return tenths == 0
        ? tr('Tętno się nie zmienia.', 'The heart rate does not change.')
        : change > 0
        ? tr(
            'Tętno rośnie średnio o $size na minutę.',
            'The heart rate rises by $size a minute on average.',
          )
        : tr(
            'Tętno spada średnio o $size na minutę.',
            'The heart rate falls by $size a minute on average.',
          );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final range = this.range;
    final (:from, :to) = range ?? (from: Duration.zero, to: analysis.length);
    final numbers = analysis.rangeBetween(from, to);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          '$_title · ${formatClock(from)}–${formatClock(to)}',
          style: theme.textTheme.titleMedium,
        ),
        if (numbers == null)
          Text(
            tr(
              'Zegarek nic tu nie zmierzył.',
              'The watch measured nothing here.',
            ),
            style: muted,
          )
        else ...[
          Wrap(
            spacing: 26,
            runSpacing: 8,
            children: [
              StatTile(
                label: tr('Średnie', 'Average'),
                value: '${numbers.average.round()}',
              ),
              StatTile(label: tr('Maks.', 'Max'), value: '${numbers.highest}'),
              StatTile(label: tr('Min.', 'Min'), value: '${numbers.lowest}'),
              if (range != null)
                StatTile(
                  label: tr('Zmiana', 'Change'),
                  value: numbers.change > 0
                      ? '+${numbers.change}'
                      : '${numbers.change}'.replaceFirst('-', '−'),
                ),
            ],
          ),
          Text(_describe(numbers, to - from), style: muted),
        ],
      ],
    );
  }
}

/// Wskaźniki całego treningu, każdy z krótkim objaśnieniem.
class _MetricsCard extends StatelessWidget {
  const _MetricsCard(this.analysis);

  final HeartRateAnalysis analysis;

  bool get _isIntervals => analysis.intervals.length > 1;

  List<({String label, String value, String detail})> get _metrics {
    final result = analysis.entry.result;
    return [
      if (analysis.workAverage case final average?)
        (
          label: _isIntervals
              ? tr('Średnio w interwałach', 'Average in the intervals')
              : tr('Średnio w wysiłku', 'Average in the work'),
          value: '${average.round()}',
          detail: tr(
            'bez rozgrzewki, przerw i rozchodzenia',
            'without the warm-up, recoveries and cooldown',
          ),
        ),
      if ((analysis.timeNearMax, analysis.zones) case (
        final time?,
        final zones?,
      ))
        (
          label: tr('Powyżej 90% maksymalnego', 'Above 90% of the maximum'),
          value: formatClock(time),
          detail: tr(
            'czyli od ${zones.nearMax} ud./min, w całym treningu',
            'that is from ${zones.nearMax} bpm, whole workout',
          ),
        ),
      if (analysis.averageDrop case final drop?)
        (
          label: tr(
            'Spadek po ${analysis.dropTime!.inSeconds} s',
            'Drop after ${analysis.dropTime!.inSeconds} s',
          ),
          value: formatDrop(drop),
          detail: _isIntervals
              ? tr('średnio po interwale', 'average after an interval')
              : tr('po zakończeniu wysiłku', 'after the work ends'),
        ),
      if (analysis.drift case final drift?)
        (
          label: tr('Dryf tętna', 'Cardiac drift'),
          value: formatDrift(drift),
          detail: _describeDrift(drift),
        ),
      if (analysis.targetShares case (
        :final below,
        :final inside,
        :final above,
      ))
        (
          label: tr('W zaplanowanej strefie', 'In the planned zone'),
          value: _percent(inside),
          detail: tr(
            'czasu wysiłku; wyżej ${_percent(above)}, niżej ${_percent(below)}',
            'of the work time; above ${_percent(above)}, '
                'below ${_percent(below)}',
          ),
        ),
      if (analysis.perBeat case final output?)
        (
          label: tr('Na jedno uderzenie serca', 'Per heartbeat'),
          value: output.label,
          detail: _describeOutput(result.metric),
        ),
      if (analysis.trimp case final load?)
        (
          label: 'TRIMP',
          value: '${load.round()}',
          detail: tr(
            'minuty w strefach razy numer strefy',
            'minutes in the zones times the zone number',
          ),
        ),
      if (analysis.entry.effortLoad case final load?)
        (
          label: tr('RPE × minuty', 'RPE × minutes'),
          value: '${load.round()}',
          detail: 'RPE ${result.effort} × ${formatDuration(result.time)}',
        ),
    ];
  }

  static String _percent(double share) => '${(share * 100).round()}%';

  static String _describeDrift(HeartRateDrift drift) {
    final from = drift.from.round();
    final to = drift.to.round();
    return drift.intervals != null
        ? tr(
            'z $from w 2. interwale do $to w ostatnim',
            'from $from in interval 2 to $to in the last one',
          )
        : tr(
            'z $from do $to między połowami wysiłku; do 5% to mało, '
                'ponad 10% dużo',
            'from $from to $to between the halves of the work; up to 5% is '
                'low, above 10% high',
          );
  }

  static String _describeOutput(EnduranceMetric? metric) => switch (metric) {
    EnduranceMetric.power => tr(
      'praca w wysiłku; więcej znaczy wydajniej',
      'work done; more means more efficient',
    ),
    EnduranceMetric.level => tr(
      'przewyższenie w wysiłku; więcej znaczy wydajniej',
      'elevation in the work; more means more efficient',
    ),
    _ => tr(
      'droga w wysiłku; więcej znaczy wydajniej',
      'distance in the work; more means more efficient',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GroupedCard(
      children: [
        for (final metric in _metrics)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(metric.label, style: theme.textTheme.titleMedium),
                      Text(
                        metric.detail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(metric.value, style: theme.textTheme.titleLarge),
              ],
            ),
          ),
      ],
    );
  }
}

/// Skąd biorą się liczby i na ile można im wierzyć.
class _Explanations extends StatelessWidget {
  const _Explanations();

  static List<(String, String)> get _items => [
    (
      tr('Spadek tętna', 'Heart rate drop'),
      tr(
        'Różnica między średnią z ostatnich 5 s interwału a średnią z 5 s po '
            'minucie przerwy (po 30 s, gdy przerwy są krótsze). Szybszy spadek '
            'zwykle idzie w parze z lepszą formą, ale zależy też od '
            'intensywności, długości wysiłku i temperatury, więc porównuj '
            'tylko ten sam protokół.',
        'The difference between the average of the last 5 s of an interval '
            'and the average of 5 s after a minute of recovery (after 30 s '
            'when the recoveries are shorter). A faster drop usually goes with '
            'better fitness, but it also depends on the intensity, the length '
            'of the work and the temperature, so compare only the same '
            'protocol.',
      ),
    ),
    (
      tr('Dryf tętna', 'Cardiac drift'),
      tr(
        'O ile rośnie tętno przy tej samej pracy. W ciągłym wysiłku od 20 min '
            'to druga połowa do pierwszej, licząc od 10. minuty. W trzech '
            'i więcej równych interwałach to końcówka ostatniego do końcówki '
            'drugiego. Skala 5 i 10% pochodzi z praktyki trenerskiej '
            'i dotyczy ciągłego wysiłku.',
        'How much the heart rate rises at the same work. In continuous work '
            'of 20 min or more it is the second half against the first, from '
            'minute 10. In three or more equal intervals it is the end of the '
            'last one against the end of the second. The 5 and 10% scale '
            'comes from coaching practice and applies to continuous work.',
      ),
    ),
    (
      tr('Powyżej 90%', 'Above 90%'),
      tr(
        'Czas blisko tętna maksymalnego, ważny w interwałach VO2max. Tętno '
            'dogania wysiłek z opóźnieniem, więc w krótkich odcinkach pokazuje '
            'mniej, niż naprawdę pracował organizm.',
        'Time close to the maximum heart rate, important in VO2max '
            'intervals. The heart rate lags behind the effort, so in short '
            'intervals it shows less than the body really worked.',
      ),
    ),
    (
      'TRIMP',
      tr(
        'Sposób Edwardsa: minuty w Z1 razy 1, w Z2 razy 2 i tak do Z5 razy 5. '
            'Zakłada strefy od 50, 60, 70, 80 i 90% tętna maksymalnego. Mnożniki '
            'są umowne, więc patrz na zmiany z tygodnia na tydzień, a nie na '
            'samą liczbę.',
        'Edwards’ method: minutes in Z1 times 1, in Z2 times 2 and so on up '
            'to Z5 times 5. It assumes zones from 50, 60, 70, 80 and 90% of '
            'the maximum heart rate. The multipliers are arbitrary, so look at '
            'the changes from week to week rather than the number itself.',
      ),
    ),
    (
      tr('Dokładność', 'Accuracy'),
      tr(
        'Pas na klatce mierzy pewniej niż zegarek na nadgarstku, który '
            'w interwałach i przy machaniu rękami potrafi gubić puls.',
        'A chest strap is more reliable than a watch on the wrist, which can '
            'lose the pulse in intervals and with arm movement.',
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        title: Text(
          tr('Jak to liczymy', 'How we work it out'),
          style: theme.textTheme.titleMedium,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (title, text) in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  Text(
                    text,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
