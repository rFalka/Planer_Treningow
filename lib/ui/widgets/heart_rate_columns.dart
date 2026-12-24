import '../../domain/heart_rate_analysis.dart';
import '../../domain/language.dart';
import '../formatting.dart';

/// Kolumna z liczbą dla każdego interwału. Czasy są w sekundach.
class _Column {
  const _Column(this.title, this.value, this.format, {this.note, this.whole});

  final String title;
  final num? Function(IntervalHeartRate interval) value;
  final String Function(num value) format;
  final String? note;

  /// Liczba z całego wysiłku, w której dłuższy interwał waży więcej; bez niej
  /// w podsumowaniu jest zwykła średnia z interwałów.
  final double? whole;

  String cellOf(num? value) => value == null ? '–' : format(value);

  String averageOf(List<IntervalHeartRate> intervals) {
    final known = intervals.map(value).nonNulls.toList();
    final sum = known.fold(0.0, (sum, value) => sum + value);
    return cellOf(whole ?? (known.isEmpty ? null : sum / known.length));
  }
}

/// Kolumny tabeli z tętnem w interwałach. Są tylko te, dla których są dane.
class HeartRateColumns {
  HeartRateColumns._(this._analysis, this.name, List<_Column> columns)
    : _columns = [
        for (final column in columns)
          if (_analysis.intervals.any(
            (interval) => column.value(interval) != null,
          ))
            column,
      ];

  /// Tętno w samym wysiłku: jak wysoko i jak szybko tam doszło.
  factory HeartRateColumns.effort(HeartRateAnalysis analysis) =>
      HeartRateColumns._(analysis, tr('Tętno', 'Heart rate'), [
        _Column(
          tr('Śr.', 'Avg'),
          (interval) => interval.average,
          _whole,
          whole: analysis.workAverage,
        ),
        _Column(
          tr('Koniec', 'End'),
          (interval) => interval.atEnd,
          _whole,
          note: tr(
            'Koniec: średnia z ostatnich 30 s.',
            'End: the average of the last 30 s.',
          ),
        ),
        _Column(tr('Maks.', 'Max'), (interval) => interval.highest, _whole),
        _Column(
          tr('Do 90%', 'To 90%'),
          (interval) => interval.nearMaxAfter?.inSeconds,
          _clock,
          note: tr(
            'Do 90%: po jakim czasie doszło do 90% maksymalnego.',
            'To 90%: how long it took to reach 90% of the maximum.',
          ),
        ),
        _Column('≥90%', (interval) => interval.timeNearMax?.inSeconds, _clock),
      ]);

  /// Tętno w przerwie po każdym interwale: o ile i jak szybko spadło.
  factory HeartRateColumns.recovery(HeartRateAnalysis analysis) =>
      HeartRateColumns._(analysis, tr('Przerwy', 'Recoveries'), [
        if (analysis.dropTime case final time?)
          _Column(
            tr('Po ${time.inSeconds} s', 'At ${time.inSeconds} s'),
            (interval) => interval.drop,
            formatDrop,
            note: tr(
              'O ile niższe jest tętno po tylu sekundach od końca interwału.',
              'How much lower the heart rate is that long after the interval.',
            ),
          ),
        if (analysis.longDropTime case final time?)
          _Column(
            tr('Po ${time.inMinutes} min', 'At ${time.inMinutes} min'),
            (interval) => interval.longDrop,
            formatDrop,
          ),
        _Column(
          tr('Min.', 'Min'),
          (interval) => interval.lowestAfter,
          _whole,
          note: tr(
            'Min.: najniższe w przerwie.',
            'Min: the lowest in the recovery.',
          ),
        ),
      ]);

  final HeartRateAnalysis _analysis;

  /// Nazwa widoku na przełączniku.
  final String name;
  final List<_Column> _columns;

  bool get isEmpty => _columns.isEmpty;

  List<String> get header => [for (final column in _columns) column.title];

  /// Co znaczą kolumny.
  List<String> get notes => [for (final column in _columns) ?column.note];

  List<String> cellsOf(IntervalHeartRate interval) => [
    for (final column in _columns) column.cellOf(column.value(interval)),
  ];

  /// Średnie z wszystkich interwałów, które mają daną liczbę.
  List<String> get averages => [
    for (final column in _columns) column.averageOf(_analysis.intervals),
  ];

  static String _whole(num value) => '${value.round()}';

  static String _clock(num seconds) =>
      formatClock(Duration(seconds: seconds.round()));
}

/// Spadek ze znakiem, np. „−34”, a „+3”, gdy tętno jeszcze rosło.
String formatDrop(num? drop) => switch (drop?.round()) {
  null => '–',
  0 => '0',
  final beats => beats > 0 ? '−$beats' : '+${-beats}',
};
