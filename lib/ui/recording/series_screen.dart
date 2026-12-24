import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/recording/recording.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/recording/recording_comparison.dart';
import '../../domain/recording/workout_series.dart';
import '../formatting.dart';
import '../theme.dart';
import '../widgets/explanations_card.dart';
import '../widgets/large_title_bar.dart';
import '../widgets/lighter_week_note.dart';
import '../widgets/numbers_table.dart';
import '../widgets/progress_chart.dart';
import '../widgets/section_card.dart';
import 'comparison_screen.dart';
import 'series_numbers.dart';

/// Kilka treningów tego samego typu w czasie: co się zmienia, a co tylko
/// waha się z dnia na dzień.
class SeriesScreen extends StatefulWidget {
  const SeriesScreen({super.key, required this.series, required this.opened});

  static Route<void> route({
    required WorkoutSeries series,
    required RecordingAnalysis opened,
  }) => MaterialPageRoute(
    builder: (_) => SeriesScreen(series: series, opened: opened),
  );

  final WorkoutSeries series;

  /// Trening otwarty w narzędziu; to z nim porównuje się każdy inny.
  final RecordingAnalysis opened;

  @override
  State<SeriesScreen> createState() => _SeriesScreenState();
}

class _SeriesScreenState extends State<SeriesScreen> {
  WorkoutSeries get _series => widget.series;

  late final _numbers = SeriesNumbers(_series);

  /// Wskaźnik na wykresie.
  late SeriesMetric? _metric = _series.metrics.firstOrNull;

  void _compare(RecordingAnalysis workout) => Navigator.of(
    context,
  ).push(ComparisonScreen.route(RecordingComparison(workout, widget.opened)));

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    final workouts = _series.workouts;
    final metric = _metric;
    final trend = metric == null ? null : _series.trendOf(metric);
    return Scaffold(
      appBar: LargeTitleBar(
        title: tr('Seria treningów', 'Workout series'),
        bottom: TitleCaption(
          [
            widget.opened.recording.activity.label,
            countOf(
              workouts.length,
              tr('trening', 'workout'),
              tr('treningi', 'workouts'),
              tr('treningów', 'workouts'),
            ),
            if (workouts.length > 1)
              '${_numbers.nameOf(workouts.first)} – '
                  '${_numbers.nameOf(workouts.last)}',
          ].join(' · '),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          if (!_series.isEnough)
            InfoNote(
              icon: Icons.info_outline_rounded,
              title: tr('Za mało treningów', 'Too few workouts'),
              text: tr(
                'Kierunek zmian widać dopiero z trzech podobnych treningów.',
                'The direction of change shows only from three similar '
                    'workouts.',
              ),
            ),
          if (metric != null && trend != null) ...[
            _ConclusionCard(_numbers.conclusionFrom(metric, trend)),
            gap,
          ],
          if (metric != null && workouts.length > 1) ...[
            _TrendChartCard(numbers: _numbers, metric: metric, trend: trend),
            gap,
          ],
          if (_series.isEnough) ...[
            _ChangesCard(
              numbers: _numbers,
              selected: metric,
              onSelected: (metric) => setState(() => _metric = metric),
            ),
            gap,
          ],
          if (workouts.isNotEmpty) ...[
            _WorkoutsCard(
              numbers: _numbers,
              opened: widget.opened,
              onSelected: _compare,
            ),
            gap,
          ],
          if (_series.omitted.isNotEmpty) ...[
            _OmittedCard(_series.omitted, isPlaced: _isPlaced),
            gap,
          ],
          ExplanationsCard(_explanations),
        ],
      ),
    );
  }

  /// Czy odcinki pochodzą z narzuconego schematu.
  bool get _isPlaced => widget.opened.split.protocol != null;

  static List<Explanation> get _explanations => [
    (
      tr('Tętno przy tej samej pracy', 'Heart rate for the same work'),
      tr(
        'Tętno z końca interwałów, a w ciągłym wysiłku średnie, przeliczone na '
            'typową pracę z całej serii. Powyżej spoczynkowego rośnie ono '
            'z pracą prawie po prostej, więc małe różnice tempa, mocy '
            'i kroków da się odliczyć. Treningi różniące się od typowego '
            'o ponad 15% są tu pominięte.',
        'The heart rate from the end of the intervals, or the average in '
            'continuous work, converted to the typical work of the whole '
            'series. Above resting it rises with work almost in a straight '
            'line, so small differences in pace, power or steps can be taken '
            'out. Workouts more than 15% away from the typical one are left '
            'out here.',
      ),
    ),
    (
      tr('Początek, koniec i pasmo', 'Start, end and the band'),
      tr(
        'To wartości z prostej dopasowanej do wszystkich treningów, więc jeden '
            'gorszy dzień ich nie zmienia. Pasmo na wykresie to zwykłe '
            'wahania wokół niej: tyle, ile widać w Twoich treningach, ale nie '
            'mniej niż typowy błąd takiego pomiaru.',
        'These are values from a straight line fitted to all the workouts, so '
            'one worse day does not change them. The band on the chart is the '
            'usual variation around it: as much as your workouts show, but no '
            'less than the typical error of such a measurement.',
      ),
    ),
    (
      tr('Kiedy zmiana jest wyraźna', 'When a change is clear'),
      tr(
        'Pogrubiona jest dopiero taka, jaka z samych wahań wyszłaby rzadziej '
            'niż raz na 20 serii. Kilka treningów w krótkim czasie rzadko '
            'wystarcza, bo forma zmienia się tygodniami.',
        'It is bold only when usual variation alone would give it less often '
            'than once in 20 series. A few workouts in a short time are '
            'rarely enough, because fitness changes over weeks.',
      ),
    ),
  ];
}

class _ConclusionCard extends StatelessWidget {
  const _ConclusionCard(this.conclusion);

  final SeriesConclusion conclusion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(conclusion.title, style: theme.textTheme.titleMedium),
            Text(
              conclusion.note,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wskaźnik w kolejnych treningach, z pasmem zwykłych wahań.
class _TrendChartCard extends StatelessWidget {
  const _TrendChartCard({
    required this.numbers,
    required this.metric,
    required this.trend,
  });

  final SeriesNumbers numbers;
  final SeriesMetric metric;
  final SeriesTrend? trend;

  @override
  Widget build(BuildContext context) {
    final points = numbers.series.pointsOf(metric);
    final trend = this.trend;
    return SectionCard(
      title: numbers.labelOf(metric),
      note: trend == null
          ? null
          : tr(
              'Pasmo to kierunek zmian i zwykłe wahania z dnia na dzień.',
              'The band is the direction of change and the usual day-to-day '
                  'variation.',
            ),
      children: [
        ProgressChart(
          key: ValueKey(metric),
          points: [
            for (final (:workout, :value) in points)
              (date: workout.recording.start.toLocal(), value: value),
          ],
          describe: (value) => numbers.format(metric, value),
          axisLabel: (value) => numbers.axisLabel(metric, value),
          least: numbers.leastSpanOf(metric, trend),
          ranges: trend == null
              ? null
              : [
                  for (final (:workout, value: _) in points)
                    (
                      low: trend.levelAt(workout) - trend.usual,
                      high: trend.levelAt(workout) + trend.usual,
                    ),
                ],
          describeRange: null,
        ),
      ],
    );
  }
}

/// Wszystkie wskaźniki od początku do końca serii.
class _ChangesCard extends StatelessWidget {
  const _ChangesCard({
    required this.numbers,
    required this.selected,
    required this.onSelected,
  });

  final SeriesNumbers numbers;
  final SeriesMetric? selected;
  final ValueChanged<SeriesMetric> onSelected;

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final metric in numbers.series.metrics)
        if (numbers.series.trendOf(metric) case final trend?)
          (metric: metric, trend: trend),
    ];
    return SectionCard(
      title: tr('Od początku do końca', 'From start to end'),
      note: tr(
        'Pogrubiona zmiana jest większa niż zwykłe wahania. Dotknij wiersza, '
            'żeby zobaczyć go na wykresie.',
        'A change in bold is larger than the usual variation. Tap a row to '
            'see it on the chart.',
      ),
      children: [
        NumbersTable(
          headers: [
            tr('Początek', 'Start'),
            tr('Koniec', 'End'),
            tr('Zmiana', 'Change'),
          ],
          rows: [
            for (final (:metric, :trend) in rows)
              (
                label: numbers.labelOf(metric),
                cells: [
                  numbers.format(metric, trend.from),
                  numbers.format(metric, trend.to),
                  numbers.formatDifference(metric, trend.from, trend.to),
                ],
              ),
          ],
          toneOf: (row, column) => switch (column) {
            0 => NumberTone.quiet,
            1 => NumberTone.plain,
            _ when rows[row].trend.isClear => NumberTone.strong,
            _ => NumberTone.quiet,
          },
          selected: rows.indexWhere((row) => row.metric == selected),
          onSelected: (index) => onSelected(rows[index].metric),
        ),
      ],
    );
  }
}

/// Treningi po kolei, z pracą i tętnem.
class _WorkoutsCard extends StatelessWidget {
  const _WorkoutsCard({
    required this.numbers,
    required this.opened,
    required this.onSelected,
  });

  final SeriesNumbers numbers;
  final RecordingAnalysis opened;
  final ValueChanged<RecordingAnalysis> onSelected;

  bool _isOpened(RecordingAnalysis workout) =>
      workout.recording.start == opened.recording.start;

  @override
  Widget build(BuildContext context) {
    final series = numbers.series;
    final workouts = series.workouts;
    final metrics = [
      for (final metric in const [
        SeriesMetric.work,
        SeriesMetric.effortBeats,
        SeriesMetric.sameWorkBeats,
      ])
        if (series.metrics.contains(metric)) metric,
      // Bez pracy zostaje samo tętno i to, ile kosztował trening.
      if (series.channel == null && series.metrics.contains(SeriesMetric.trimp))
        SeriesMetric.trimp,
    ];
    final hasDoubts = workouts.any((workout) => workout.doubts.isNotEmpty);
    return SectionCard(
      title: tr('Treningi', 'Workouts'),
      note: [
        if (workouts.any(_isOpened) && workouts.length > 1)
          tr(
            'Dotknij treningu, żeby porównać go z otwartym: '
                '${numbers.nameOf(workouts.firstWhere(_isOpened))}.',
            'Tap a workout to compare it with the open one: '
                '${numbers.nameOf(workouts.firstWhere(_isOpened))}.',
          ),
        if (hasDoubts)
          tr(
            'Przy treningu z gwiazdką pomiar tętna jest niepewny; po otwarciu '
                'pliku zobaczysz dlaczego.',
            'For a workout with an asterisk the heart rate measurement is '
                'uncertain; open the file to see why.',
          ),
      ].join(' '),
      children: [
        NumbersTable(
          headers: [for (final metric in metrics) _headerOf(metric)],
          rows: [
            for (final workout in workouts)
              (
                label:
                    '${numbers.nameOf(workout)}'
                    '${workout.doubts.isEmpty ? '' : ' *'}',
                cells: [
                  for (final metric in metrics)
                    switch (series.valueOf(metric, workout)) {
                      final value? => numbers.format(metric, value),
                      null => '–',
                    },
                ],
              ),
          ],
          toneOf: (_, column) => switch (metrics[column]) {
            SeriesMetric.sameWorkBeats => NumberTone.strong,
            _ => NumberTone.plain,
          },
          selected: workouts.indexWhere(_isOpened),
          onSelected: (index) {
            if (!_isOpened(workouts[index])) onSelected(workouts[index]);
          },
        ),
      ],
    );
  }

  String _headerOf(SeriesMetric metric) => switch (metric) {
    SeriesMetric.work => numbers.series.channel!.headerIn(numbers.activity),
    SeriesMetric.effortBeats => tr('tętno', 'heart rate'),
    SeriesMetric.sameWorkBeats => tr('ta sama praca', 'same work'),
    _ => numbers.labelOf(metric),
  };
}

/// Treningi, które nie pasują do serii, i dlaczego.
class _OmittedCard extends StatelessWidget {
  const _OmittedCard(this.omitted, {required this.isPlaced});

  final List<OmittedWorkout> omitted;

  /// Czy treningi dzieli narzucony schemat.
  final bool isPlaced;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: tr('Poza serią', 'Left out'),
      children: [
        for (final reason in OmissionReason.values)
          if ([
                for (final workout in omitted)
                  if (workout.reason == reason) workout.recording,
              ]
              case final recordings when recordings.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(_describe(reason), style: theme.textTheme.bodyLarge),
                Text(
                  recordings.map(_nameOf).join(', '),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
      ],
    );
  }

  static String _nameOf(Recording recording) => noBreak(
    recording.hasDate
        ? formatShortDate(recording.start.toLocal())
        : '${recording.activity.label} ${formatClock(recording.length)}',
  );

  String _describe(OmissionReason reason) => switch (reason) {
    OmissionReason.noDate => tr(
      'Nie wiadomo, z kiedy są',
      'Their date is unknown',
    ),
    OmissionReason.otherActivity => tr('Inna dyscyplina', 'A different sport'),
    OmissionReason.otherIntervals =>
      isPlaced
          ? tr('Schemat do nich nie pasuje', 'The scheme does not fit them')
          : tr(
              'Inny układ interwałów. Gdy to pomyłka, narzuć schemat w otwartym '
                  'treningu',
              'A different set of intervals. If that is wrong, impose a scheme '
                  'in the open workout',
            ),
    OmissionReason.otherWork => tr(
      'Zupełnie inne tempo, moc albo kroki',
      'A completely different pace, power or step rate',
    ),
  };
}
