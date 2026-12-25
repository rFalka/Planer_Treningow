import '../../domain/language.dart';
import '../../domain/recording/activity.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/heart_rate_overlay.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/recording/workout_series.dart';
import '../../domain/time_range.dart';
import '../formatting.dart';
import '../widgets/interval_response_card.dart';
import '../widgets/numbers_table.dart';
import 'comparison_numbers.dart';
import 'efficiency_card.dart';

/// Wniosek z jednego wskaźnika: co się zmieniło i jak to czytać.
typedef SeriesConclusion = ({String title, String note});

/// Jak nazwać i zapisać wskaźniki jednej serii treningów.
class SeriesNumbers {
  const SeriesNumbers(this.series);

  final WorkoutSeries series;

  Activity get activity => series.workouts.last.recording.activity;

  bool get _hasIntervals => series.workouts.last.split.hasIntervals;

  String labelOf(SeriesMetric metric) => switch (metric) {
    SeriesMetric.sameWorkBeats => tr(
      'Tętno przy tej samej pracy',
      'Heart rate for the same work',
    ),
    SeriesMetric.capacity => tr('Szacowany VO2max', 'Estimated VO2max'),
    SeriesMetric.work => switch (series.channel!) {
      Channel.speed => activity.speedUnit.label,
      final channel =>
        '${channel.labelIn(activity)} (${channel.unitIn(activity)})',
    },
    SeriesMetric.effortBeats =>
      _hasIntervals
          ? tr(
              'Tętno pod koniec interwałów',
              'Heart rate at the end of the intervals',
            )
          : tr('Średnie tętno', 'Average heart rate'),
    SeriesMetric.warmUpBeats => tr(
      'Tętno na koniec rozgrzewki',
      'Heart rate at the end of the warm-up',
    ),
    SeriesMetric.drop => _dropAfter(
      series.workouts.first.heartRate?.dropTime ?? const Duration(minutes: 1),
    ),
    SeriesMetric.longDrop => _dropAfter(const Duration(minutes: 2)),
    SeriesMetric.nearMax => tr(
      'Od 90% maks. w interwałach',
      'From 90% of max in the intervals',
    ),
    SeriesMetric.change => tr('Zmiana w trakcie', 'Change during the workout'),
    SeriesMetric.trimp => 'TRIMP',
  };

  static String _dropAfter(Duration time) => tr(
    'Spadek po ${formatDropTime(time)}',
    'Drop after ${formatDropTime(time)}',
  );

  String format(SeriesMetric metric, double value) => switch (metric) {
    SeriesMetric.work => series.channel!.plain(value, activity),
    SeriesMetric.nearMax => _formatMinutes(value),
    SeriesMetric.change => formatChange(value),
    _ => '${value.round()}',
  };

  /// Wartość, która sama mówi, czym jest, np. „4:15/km” albo „tętno 179”.
  String describe(SeriesMetric metric, double value) => switch (metric) {
    SeriesMetric.work => series.channel!.format(value, activity),
    _ => '${headerOf(metric)} ${format(metric, value)}',
  };

  /// Różnica ze znakiem. Liczy się z tego, co widać, żeby 195 i 206 zawsze
  /// dawało 11.
  String formatDifference(SeriesMetric metric, double from, double to) =>
      switch (metric) {
        SeriesMetric.work => formatWorkChange(
          series.channel!,
          activity,
          from,
          to,
        ),
        SeriesMetric.nearMax => formatSignedClock(_timeOf(to) - _timeOf(from)),
        SeriesMetric.change => formatPoints(from, to),
        _ => formatSigned(to.round() - from.round()),
      };

  /// Podpis podziałki na wykresie.
  String axisLabel(SeriesMetric metric, double value) => switch (metric) {
    SeriesMetric.work => series.channel!.plain(value, activity),
    SeriesMetric.nearMax => '${formatNumber(value)} min',
    SeriesMetric.change => formatChange(value),
    _ => formatNumber(value),
  };

  /// Taka rozpiętość osi, przy której zwykłe wahania nie wyglądają na dużą
  /// zmianę.
  double leastSpanOf(SeriesMetric metric, SeriesTrend? trend) =>
      switch (metric) {
        SeriesMetric.work => (trend?.from ?? 0).abs() * 0.1 + 0.01,
        SeriesMetric.nearMax => 3,
        SeriesMetric.change => 6,
        SeriesMetric.capacity => 8,
        SeriesMetric.trimp => 30,
        _ => 12,
      };

  static Duration _timeOf(double minutes) =>
      Duration(seconds: (minutes * 60).round());

  static String _formatMinutes(double minutes) => formatClock(_timeOf(minutes));

  /// Interwały w skrócie, np. „4 × 4:00”, a różnej długości sama ich liczba;
  /// `null` w ciągłym wysiłku.
  String? get pattern {
    if (!_hasIntervals) return null;
    final workouts = series.workouts;
    final work = [for (final workout in workouts) ...workout.split.work];
    final count = workouts.last.split.work.length;
    if (!workouts.every(AverageIntervals.fits)) return '$count';
    final seconds = work.meanOf((range) => range.length.inSeconds.toDouble())!;
    // Interwały z zegarka są zwykle o sekundę albo dwie dłuższe lub krótsze.
    final length = Duration(seconds: (seconds / 5).round() * 5);
    return '$count × ${formatClock(length)}';
  }

  /// Czy wniosek o [metric] ma zastrzeżenie: zmiana mogła wyjść z samych
  /// wahań albo z mocniejszego wysiłku, a nie z formy.
  bool isUncertain(SeriesMetric metric, SeriesTrend trend) =>
      !trend.isClear || _isFitter(metric, trend) && series.isNearLimit;

  /// Czy zmiana znaczy lepszą formę.
  static bool _isFitter(SeriesMetric metric, SeriesTrend trend) =>
      switch (metric) {
        SeriesMetric.sameWorkBeats => trend.change < 0,
        SeriesMetric.capacity => trend.change > 0,
        _ => false,
      };

  SeriesConclusion conclusionFrom(SeriesMetric metric, SeriesTrend trend) {
    final change = formatDifference(metric, trend.from, trend.to);
    if (!trend.isClear) {
      return (
        title: tr('Bez wyraźnej zmiany', 'No clear change'),
        note: tr(
          'Między początkiem a końcem wyszło $change, ale z samych zwykłych '
              'wahań mogło wyjść nawet ${_marginOf(metric, trend)}.',
          'The difference between the start and the end is $change, but usual '
              'variation alone could give up to ${_marginOf(metric, trend)}.',
        ),
      );
    }
    final conclusion = _clearChange(
      metric,
      isUp: trend.change > 0,
      change: change,
      size: change.replaceFirst(RegExp('^[+−]'), ''),
    );
    return isUncertain(metric, trend)
        ? (
            title: conclusion.title,
            note: tr(
              'Praca też rosła, a blisko tętna maksymalnego serce już za nią '
                  'nie nadąża. Część tej zmiany może więc pochodzić z samego '
                  'mocniejszego wysiłku.',
              'The work grew too, and close to the maximum heart rate the '
                  'heart no longer keeps up with it. So part of this change '
                  'may come from the harder effort alone.',
            ),
          )
        : conclusion;
  }

  String _marginOf(SeriesMetric metric, SeriesTrend trend) => switch (metric) {
    // Tempo to czas na kilometr, więc zakres liczy się od początku.
    SeriesMetric.work
        when series.channel == Channel.speed && activity.speedUnit.isPace =>
      formatWorkChange(
        Channel.speed,
        activity,
        trend.from,
        trend.from + trend.margin,
      ).replaceFirst(RegExp('^[+−]'), '±'),
    SeriesMetric.work => '±${series.channel!.plain(trend.margin, activity)}',
    SeriesMetric.nearMax => '±${_formatMinutes(trend.margin)}',
    SeriesMetric.change => formatPoints(0, trend.margin).replaceFirst('+', '±'),
    _ => '±${trend.margin.ceil()}',
  };

  static SeriesConclusion _clearChange(
    SeriesMetric metric, {
    required bool isUp,
    required String change,
    required String size,
  }) => switch (metric) {
    SeriesMetric.sameWorkBeats =>
      isUp
          ? (
              title: tr(
                'Przy tej samej pracy tętno wzrosło o $size',
                'For the same work the heart rate rose by $size',
              ),
              note: tr(
                'Tak bywa po przerwie w treningach, ale też w upale, przy '
                    'niewyspaniu albo w chorobie.',
                'This happens after a break from training, but also in the '
                    'heat, with poor sleep or during an illness.',
              ),
            )
          : (
              title: tr(
                'Przy tej samej pracy tętno spadło o $size',
                'For the same work the heart rate fell by $size',
              ),
              note: tr(
                'Zwykle to rosnąca wydolność. Tętno obniża też duże '
                    'zmęczenie, więc sprawdź, czy praca nie spada.',
                'This is usually growing fitness. Heavy fatigue lowers the '
                    'heart rate too, so check that the work is not falling.',
              ),
            ),
    SeriesMetric.capacity => (
      title: isUp
          ? tr(
              'Szacowany VO2max wyższy o $size',
              'Estimated VO2max up by $size',
            )
          : tr(
              'Szacowany VO2max niższy o $size',
              'Estimated VO2max down by $size',
            ),
      note: tr(
        'Zmiana jest dużo pewniejsza niż sama wartość. Liczy się z tych samych '
            'danych co tętno przy tej samej pracy, więc nie jest drugim '
            'dowodem.',
        'The change is much more certain than the value itself. It comes from '
            'the same data as the heart rate for the same work, so it is not a '
            'second proof.',
      ),
    ),
    SeriesMetric.work => (
      title: isUp
          ? tr('Więcej pracy: $change', 'More work: $change')
          : tr('Mniej pracy: $change', 'Less work: $change'),
      note: tr(
        'Czytaj ją razem z tętnem przy tej samej pracy: dopiero ono mówi, '
            'jakim kosztem.',
        'Read it together with the heart rate for the same work, which tells '
            'you at what cost.',
      ),
    ),
    SeriesMetric.effortBeats => (
      title: isUp
          ? tr('Tętno w wysiłku wyższe o $size', 'Heart rate up by $size')
          : tr('Tętno w wysiłku niższe o $size', 'Heart rate down by $size'),
      note: tr(
        'Samo tętno nie mówi jeszcze o formie, bo zależy też od tego, jak '
            'ciężko było.',
        'The heart rate alone says nothing about fitness yet, because it also '
            'depends on how hard the work was.',
      ),
    ),
    SeriesMetric.warmUpBeats => (
      title: isUp
          ? tr(
              'Rozgrzewka kończy się tętnem wyższym o $size',
              'The warm-up ends with the heart rate $size higher',
            )
          : tr(
              'Rozgrzewka kończy się tętnem niższym o $size',
              'The warm-up ends with the heart rate $size lower',
            ),
      note: tr(
        'Jeśli rozgrzewka była zawsze taka sama, niższe tętno to zwykle '
            'lepsza forma.',
        'If the warm-up was always the same, a lower heart rate usually means '
            'better fitness.',
      ),
    ),
    SeriesMetric.drop || SeriesMetric.longDrop => (
      title: isUp
          ? tr(
              'W przerwie tętno spada o $size więcej',
              'In the recovery the heart rate drops $size more',
            )
          : tr(
              'W przerwie tętno spada o $size mniej',
              'In the recovery the heart rate drops $size less',
            ),
      note: tr(
        'Większy spadek to zwykle lepsza wydolność. Zależy też od tego, czy '
            'w przerwie stoisz, czy idziesz.',
        'A bigger drop usually means better fitness. It also depends on '
            'whether you stand or walk in the recovery.',
      ),
    ),
    SeriesMetric.nearMax => (
      title: isUp
          ? tr(
              'Więcej czasu od 90% maks.: $change',
              'More time from 90% of max: $change',
            )
          : tr(
              'Mniej czasu od 90% maks.: $change',
              'Less time from 90% of max: $change',
            ),
      note: tr(
        'To bodziec dla wydolności, a nie jej miara.',
        'This is a stimulus for fitness, not a measure of it.',
      ),
    ),
    SeriesMetric.change => (
      title: isUp
          ? tr(
              'Wydajność trzyma się dłużej: $change',
              'Efficiency holds up better: $change',
            )
          : tr(
              'Pod koniec wydajność spada bardziej: $change',
              'Efficiency fades more towards the end: $change',
            ),
      note: tr(
        'Im mniejszy spadek w trakcie treningu, tym lepsza odporność na '
            'zmęczenie.',
        'The smaller the fall during the workout, the better the resistance '
            'to fatigue.',
      ),
    ),
    SeriesMetric.trimp => (
      title: isUp
          ? tr('Obciążenie wyższe o $size', 'Load up by $size')
          : tr('Obciążenie niższe o $size', 'Load down by $size'),
      note: tr(
        'TRIMP łączy czas i tętno. Mówi, ile kosztował trening, a nie jaka '
            'jest forma.',
        'TRIMP combines time and heart rate. It tells you what the workout '
            'cost, not how fit you are.',
      ),
    ),
  };

  /// Od pierwszego do ostatniego treningu, np. „1 cze – 22 cze”; `null`, gdy
  /// jest jeden.
  String? get period => series.workouts.length < 2
      ? null
      : '${nameOf(series.workouts.first)} – ${nameOf(series.workouts.last)}';

  /// Wskaźniki z kierunkiem zmian, po kolei.
  List<({SeriesMetric metric, SeriesTrend trend})> get trends => [
    for (final metric in series.metrics)
      if (series.trendOf(metric) case final trend?)
        (metric: metric, trend: trend),
  ];

  /// Wartość na początku, na końcu i różnica.
  NumbersRow changeOf(SeriesMetric metric, SeriesTrend trend) => (
    label: labelOf(metric),
    cells: [
      format(metric, trend.from),
      format(metric, trend.to),
      formatDifference(metric, trend.from, trend.to),
    ],
  );

  /// Nagłówki kolumn z [changeOf].
  static List<String> get changeHeaders => [
    tr('Początek', 'Start'),
    tr('Koniec', 'End'),
    tr('Zmiana', 'Change'),
  ];

  /// Co stoi przy każdym treningu na liście.
  List<SeriesMetric> get listed => [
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

  /// Podpis kolumny z [listed]; krótszy niż [labelOf].
  String headerOf(SeriesMetric metric) => switch (metric) {
    SeriesMetric.work => series.channel!.headerIn(activity),
    SeriesMetric.effortBeats => tr('tętno', 'heart rate'),
    SeriesMetric.sameWorkBeats => tr('ta sama praca', 'same work'),
    _ => labelOf(metric),
  };

  /// Trening z wartościami z [listed]. Gwiazdka znaczy niepewny pomiar.
  NumbersRow rowOf(RecordingAnalysis workout) => (
    label: '${nameOf(workout)}${workout.doubts.isEmpty ? '' : ' *'}',
    cells: [
      for (final metric in listed)
        switch (series.valueOf(metric, workout)) {
          final value? => format(metric, value),
          null => '–',
        },
    ],
  );

  /// Data treningu, a gdy tego dnia był jeszcze jeden, także godzina.
  String nameOf(RecordingAnalysis workout) {
    final date = workout.recording.start.toLocal();
    final day = formatShortDate(date);
    final sameDay = series.workouts.where(
      (other) => formatShortDate(other.recording.start.toLocal()) == day,
    );
    return sameDay.length > 1 ? '$day, ${formatHour(date)}' : day;
  }
}
