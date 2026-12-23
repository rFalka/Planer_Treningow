import 'dart:math' as math;

import '../errors.dart';
import '../heart_rate_track.dart';
import '../heart_rate_zones.dart';
import '../language.dart';
import '../time_range.dart';
import 'activity.dart';
import 'channel.dart';
import 'smoothing.dart';

/// Pomiary zegarka z jednej chwili.
typedef RecordSample = ({DateTime time, Map<Channel, double> values});

/// Liczby jednego kanału we fragmencie zapisu; `change` to różnica między
/// końcem a początkiem.
typedef ChannelRange = ({
  double average,
  double highest,
  double lowest,
  double change,
});

/// Trening z pliku zegarka: w każdym kanale jedna wartość na sekundę.
///
/// Zegarki zapisują pomiary co sekundę albo rzadziej, gdy nic się nie
/// zmienia. Krótkie przerwy wypełnia prosta między sąsiednimi pomiarami,
/// a dłuższe, np. pauza, zostają puste.
class Recording {
  Recording({
    required this.activity,
    required this.start,
    required Map<Channel, List<double>> channels,
    this.zones,
    this.uncorrected,
  }) : _channels = Map.unmodifiable(channels),
       assert(
         channels.values.every(
           (values) => values.length == channels.values.first.length,
         ),
         'Kanały muszą mieć tę samą długość.',
       );

  /// Układa [samples] w równe sekundy. Kolejność nie ma znaczenia,
  /// a wartości, które musiały być pomyłką czujnika, są pomijane.
  factory Recording.fromSamples(
    Iterable<RecordSample> samples, {
    Activity activity = Activity.other,
    HeartRateZones? zones,
  }) {
    final sorted = [
      for (final sample in samples)
        if (sample.values.isNotEmpty) sample,
    ]..sort((a, b) => a.time.compareTo(b.time));
    if (sorted.isEmpty) {
      throw ValidationException(
        tr(
          'W tym pliku nie ma pomiarów z treningu.',
          'There are no workout readings in this file.',
        ),
      );
    }
    final start = sorted.first.time;
    final length = sorted.last.time.difference(start).inSeconds + 1;
    if (length > const Duration(days: 1).inSeconds) {
      throw ValidationException(
        tr(
          'Ten plik obejmuje więcej niż dobę. Wybierz plik z jednego '
              'treningu.',
          'This file covers more than a day. Choose a file with one workout.',
        ),
      );
    }
    final channels = <Channel, List<double>>{};
    for (final channel in Channel.values) {
      final values = _spread(sorted, channel, start, length);
      if (values != null) channels[channel] = values;
    }
    _complete(channels, length);
    if (channels.isEmpty) {
      throw ValidationException(
        tr(
          'W tym pliku nie ma pomiarów z treningu.',
          'There are no workout readings in this file.',
        ),
      );
    }
    return Recording(
      activity: activity,
      start: start,
      channels: channels,
      zones: zones,
    );
  }

  /// Sekunda bez pomiaru.
  static const missing = double.nan;

  /// Najdłuższa przerwa między pomiarami, którą jeszcze się wypełnia.
  static const _longestGap = 15;

  /// Kanał zmierzony w mniej niż jednej pięćdziesiątej treningu to resztka
  /// po czujniku z innej dyscypliny.
  static const _leastMeasured = 50;

  /// Kanał co sekundę; `null`, gdy zegarek go nie mierzył.
  static List<double>? _spread(
    List<RecordSample> samples,
    Channel channel,
    DateTime start,
    int length,
  ) {
    final values = List.filled(length, missing);
    int? last;
    var isIdle = channel.canBeIdle;
    for (final sample in samples) {
      final value = sample.values[channel];
      if (value == null || !channel.isPlausible(value)) continue;
      final second = sample.time.difference(start).inSeconds;
      // Dwa pomiary w jednej sekundzie: zostaje pierwszy.
      if (second == last) continue;
      if (last != null && second - last <= _longestGap) {
        final from = values[last];
        final holds = channel.stopsAtOnce && (from == 0 || value == 0);
        for (var step = 1; step < second - last; step++) {
          values[last + step] = holds
              ? from
              : from + (value - from) * step / (second - last);
        }
      }
      values[second] = value;
      if (value != 0) isIdle = false;
      last = second;
    }
    final measured = values.where((value) => !value.isNaN).length;
    return isIdle || measured * _leastMeasured < length ? null : values;
  }

  /// Uzupełnia prędkość z dystansu, a dystans z prędkości.
  static void _complete(Map<Channel, List<double>> channels, int length) {
    final distance = channels[Channel.distance];
    final speed = channels[Channel.speed];
    if (speed == null && distance != null) {
      channels[Channel.speed] = [
        for (var second = 0; second < length; second++)
          _speedAround(second, distance),
      ];
    }
    if (distance == null && speed != null) {
      var sum = 0.0;
      channels[Channel.distance] = [
        for (final value in speed) value.isNaN ? sum : sum += value,
      ];
    }
  }

  /// Prędkość z drogi w pięciu sekundach wokół [second], a przy pauzie
  /// w krótszym czasie.
  static double _speedAround(int second, List<double> distance) {
    if (distance[second].isNaN) return missing;
    var (from, to) = (second, second);
    while (from > 0 && second - from < 2 && !distance[from - 1].isNaN) {
      from--;
    }
    while (to < distance.length - 1 &&
        to - second < 2 &&
        !distance[to + 1].isNaN) {
      to++;
    }
    return to == from
        ? missing
        : math.max(0, (distance[to] - distance[from]) / (to - from));
  }

  final Activity activity;

  /// Początek zapisu; zegarek bez ustawionej daty liczy czas od włączenia,
  /// co sprawdza [hasDate].
  final DateTime start;
  final Map<Channel, List<double>> _channels;

  /// Strefy tętna ustawione w zegarku; `null`, gdy plik ich nie podaje.
  final HeartRateZones? zones;

  /// Zapis sprzed poprawienia kroków, które zegarek policzył podwójnie;
  /// `null`, gdy nie było czego poprawiać.
  final Recording? uncorrected;

  /// Ile sekund obejmuje zapis, razem z pauzami.
  int get seconds => _channels.values.first.length;

  Duration get length => Duration(seconds: seconds);

  TimeRange get whole => (from: Duration.zero, to: length);

  DateTime get end => start.add(length);

  bool get hasDate => isDate(start);

  /// Czy zegarek znał datę. Bez niej czas liczy się od 1989 roku.
  static bool isDate(DateTime time) => time.year >= 1999;

  bool has(Channel channel) => _channels.containsKey(channel);

  /// Wartości w kolejnych sekundach, z [missing] tam, gdzie nie ma pomiaru.
  /// Kanał, którego zegarek nie mierzył, daje pustą listę.
  List<double> valuesOf(Channel channel) => _channels[channel] ?? const [];

  /// Kanały z własnym wykresem, które są w tym pliku.
  List<Channel> get charted => [
    for (final channel in Channel.charted)
      if (has(channel) && (channel != Channel.altitude || activity.hasTerrain))
        channel,
  ];

  /// Kanał, który najlepiej mówi o pracy w tej dyscyplinie: na schodach
  /// kroki, w biegu tempo, a na rowerze i wioślarzu moc. `null`, gdy zegarek
  /// mierzył samo tętno.
  Channel? get mainWork => [
    if (activity.isPacedByCadence) Channel.cadence,
    if (!activity.hasSteps) Channel.power,
    Channel.speed,
    Channel.power,
  ].where(has).firstOrNull;

  /// Czy jest z czego narysować trasę.
  bool get hasRoute => has(Channel.latitude) && has(Channel.longitude);

  /// Wartości wygładzone do wykresu: średnie z [width] sekund wokół każdej,
  /// ale bez zaklejania przerw w pomiarze.
  List<double> smoothedOf(Channel channel, int width) {
    final values = valuesOf(channel);
    if (width < 2) return values;
    final sums = RunningSums([
      for (final value in values) value.isNaN ? 0 : value,
    ]);
    final counts = RunningSums([
      for (final value in values) value.isNaN ? 0 : 1,
    ]);
    final reach = width ~/ 2;
    return [
      for (final (index, value) in values.indexed)
        value.isNaN
            ? missing
            : sums.sum(index - reach, index + reach + 1) /
                  counts.sum(index - reach, index + reach + 1),
    ];
  }

  /// Wartość w danej chwili; `null` bez pomiaru.
  double? valueAt(Channel channel, Duration moment) {
    final value = valuesOf(channel).elementAtOrNull(moment.inSeconds);
    return value == null || value.isNaN ? null : value;
  }

  /// Zmierzone wartości z fragmentu, po kolei.
  Iterable<double> measured(Channel channel, TimeRange range) =>
      _slice(channel, range).where((value) => !value.isNaN);

  Iterable<double> _slice(Channel channel, TimeRange range) {
    final values = valuesOf(channel);
    final from = range.from.inSeconds.clamp(0, values.length);
    return values.getRange(from, range.to.inSeconds.clamp(from, values.length));
  }

  /// Średnia we fragmencie; `null` bez pomiaru. Kadencja liczy się tylko
  /// z ruchu, a moc i prędkość także z postoju, bo to część treningu.
  ///
  /// Prędkość to droga przez czas, żeby zgadzała się z podanym dystansem.
  double? average(Channel channel, [TimeRange? range]) {
    if (channel == Channel.speed) {
      final (:from, :to) = range ?? whole;
      // Droga jest między pomiarami, a za ostatnim już nic nie ma.
      final last = Duration(seconds: seconds - 1);
      final part = (from: from, to: to < last ? to : last);
      final time = part.to <= from ? 0 : measured(channel, part).length;
      final meters = metersIn(part);
      if (time > 0 && meters != null) return meters / time;
    }
    var sum = 0.0, count = 0;
    for (final value in measured(channel, range ?? whole)) {
      if (value == 0 && channel.skipsIdle) continue;
      sum += value;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  /// Średnia z kilku fragmentów razem; dłuższy waży więcej.
  double? averageAcross(Channel channel, Iterable<TimeRange> ranges) {
    var sum = 0.0;
    var time = 0;
    for (final range in ranges) {
      final value = average(channel, range);
      if (value == null) continue;
      sum += value * range.length.inSeconds;
      time += range.length.inSeconds;
    }
    return time == 0 ? null : sum / time;
  }

  /// Czy przez większość czasu w [ranges] nic się nie działo. Średnia z tych
  /// kilku kroków, które ktoś zrobił w przerwie, nie mówi wtedy nic o całości.
  bool isIdle(Channel channel, Iterable<TimeRange> ranges) {
    var all = 0, idle = 0;
    for (final value in ranges.expand((range) => measured(channel, range))) {
      all++;
      if (value == 0) idle++;
    }
    return idle * 2 > all;
  }

  /// Liczby jednego kanału we fragmencie; `null` bez pomiaru.
  ChannelRange? rangeOf(Channel channel, [TimeRange? range]) {
    final values = [
      for (final value in measured(channel, range ?? whole))
        if (value != 0 || !channel.skipsIdle) value,
    ];
    if (values.isEmpty) return null;
    final edge = math.min(values.length, 5);
    double mean(Iterable<double> part) =>
        part.reduce((a, b) => a + b) / part.length;
    return (
      average: average(channel, range)!,
      highest: values.reduce(math.max),
      lowest: values.reduce(math.min),
      change: mean(values.skip(values.length - edge)) - mean(values.take(edge)),
    );
  }

  /// Droga we fragmencie; `null`, gdy zegarek jej nie mierzył.
  double? metersIn([TimeRange? range]) {
    final (:from, :to) = range ?? whole;
    final start = _metersAt(from.inSeconds);
    final end = _metersAt(to.inSeconds);
    return start == null || end == null ? null : math.max(0, end - start);
  }

  /// Droga od początku zapisu do [second]; w pauzie ostatnia znana.
  double? _metersAt(int second) {
    final values = valuesOf(Channel.distance);
    for (var index = math.min(second, values.length - 1); index >= 0; index--) {
      if (!values[index].isNaN) return values[index];
    }
    for (final value in values) {
      if (!value.isNaN) return value;
    }
    return null;
  }

  /// Łączny czas pauz, czyli przerw, w których zegarek nic nie zapisał.
  Duration pausesIn([TimeRange? range]) {
    final (:from, :to) = range ?? whole;
    var count = 0;
    for (
      var second = from.inSeconds;
      second < to.inSeconds && second < seconds;
      second++
    ) {
      if (_channels.values.every((values) => values[second].isNaN)) count++;
    }
    return Duration(seconds: count);
  }

  /// Tętno w postaci, którą czyta analiza interwałów; `null` bez pomiaru.
  HeartRateTrack? get heartRate {
    final values = valuesOf(Channel.heartRate);
    if (values.every((value) => value.isNaN)) return null;
    return HeartRateTrack(
      start: start,
      beats: [
        for (final value in values)
          value.isNaN ? HeartRateTrack.missing : value.round(),
      ],
      addedAt: start,
    );
  }

  /// Sam fragment, bez reszty treningu.
  Recording cut(TimeRange range) {
    final from = range.from.inSeconds.clamp(0, seconds - 1);
    final to = range.to.inSeconds.clamp(from + 1, seconds);
    return Recording(
      activity: activity,
      start: start.add(Duration(seconds: from)),
      zones: zones,
      uncorrected: uncorrected?.cut(range),
      channels: {
        for (final MapEntry(key: channel, value: values) in _channels.entries)
          if (values.getRange(from, to).any((value) => !value.isNaN))
            channel: values.sublist(from, to),
      },
    );
  }

  /// Ten sam zapis poprzedzony czasem bez pomiarów, żeby nałożyć go na inny.
  Recording delayedBy(Duration delay) => delay == Duration.zero
      ? this
      : Recording(
          activity: activity,
          start: start.subtract(delay),
          zones: zones,
          channels: {
            for (final MapEntry(key: channel, value: values)
                in _channels.entries)
              channel: [...List.filled(delay.inSeconds, missing), ...values],
          },
        );

  Recording withChannel(Channel channel, List<double> values) => Recording(
    activity: activity,
    start: start,
    zones: zones,
    uncorrected: uncorrected?.withChannel(channel, values),
    channels: {..._channels, channel: values},
  );

  /// Zapis z poprawionym kanałem, który pamięta, jak wyglądał przed poprawką.
  Recording withCorrected(Channel channel, List<double> values) => Recording(
    activity: activity,
    start: start,
    zones: zones,
    uncorrected: uncorrected ?? this,
    channels: {..._channels, channel: values},
  );
}
