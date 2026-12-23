import '../../domain/heart_rate_analysis.dart';
import '../../domain/language.dart';
import '../formatting.dart';

/// Kolumna z liczbą dla każdego interwału. Czasy są w sekundach.
typedef _Column = ({
  String title,
  num? Function(IntervalHeartRate interval) value,
  String Function(num value) format,
  String? note,
});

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
        (
          title: tr('Śr.', 'Avg'),
          value: (interval) => interval.average,
          format: _whole,
          note: null,
        ),
        (
          title: tr('Koniec', 'End'),
          value: (interval) => interval.atEnd,
          format: _whole,
          note: tr(
            'Koniec: średnia z ostatnich 30 s.',
            'End: the average of the last 30 s.',
          ),
        ),
        (
          title: tr('Maks.', 'Max'),
          value: (interval) => interval.highest,
          format: _whole,
          note: null,
        ),
        (
          title: tr('Do 90%', 'To 90%'),
          value: (interval) => interval.nearMaxAfter?.inSeconds,
          format: _clock,
          note: tr(
            'Do 90%: po jakim czasie doszło do 90% maksymalnego.',
            'To 90%: how long it took to reach 90% of the maximum.',
          ),
        ),
        (
          title: '≥90%',
          value: (interval) => interval.timeNearMax?.inSeconds,
          format: _clock,
          note: null,
        ),
      ]);

  /// Tętno w przerwie po każdym interwale: o ile i jak szybko spadło.
  factory HeartRateColumns.recovery(HeartRateAnalysis analysis) =>
      HeartRateColumns._(analysis, tr('Przerwy', 'Recoveries'), [
        if (analysis.dropTime case final time?)
          (
            title: tr('Po ${time.inSeconds} s', 'At ${time.inSeconds} s'),
            value: (interval) => interval.drop,
            format: formatDrop,
            note: tr(
              'O ile niższe jest tętno po tylu sekundach od końca interwału.',
              'How much lower the heart rate is that long after the interval.',
            ),
          ),
        if (analysis.longDropTime case final time?)
          (
            title: tr('Po ${time.inMinutes} min', 'At ${time.inMinutes} min'),
            value: (interval) => interval.longDrop,
            format: formatDrop,
            note: null,
          ),
        (
          title: tr('Min.', 'Min'),
          value: (interval) => interval.lowestAfter,
          format: _whole,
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
    for (final column in _columns) _cell(column, column.value(interval)),
  ];

  /// Średnie z wszystkich interwałów, które mają daną liczbę.
  List<String> get averages => [
    for (final column in _columns)
      () {
        final known = _analysis.intervals.map(column.value).nonNulls.toList();
        final sum = known.fold(0.0, (sum, value) => sum + value);
        return _cell(column, known.isEmpty ? null : sum / known.length);
      }(),
  ];

  static String _cell(_Column column, num? value) =>
      value == null ? '–' : column.format(value);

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
