import 'dart:math' as math;

import '../time_range.dart';
import 'activity.dart';
import 'channel.dart';
import 'recording.dart';
import 'smoothing.dart';

/// Najlepszy wynik na danym czasie: kiedy był i jaka była średnia.
typedef BestAverage = ({TimeRange range, double value});

/// Najszybszy odcinek o danej długości i jego czas co do ułamka sekundy.
typedef FastestDistance = ({int meters, TimeRange range, double seconds});

/// Najlepsze odcinki z całego treningu.
class BestEfforts {
  BestEfforts(this._recording);

  final Recording _recording;

  static const _times = [
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
    Duration(minutes: 10),
    Duration(minutes: 20),
    Duration(minutes: 30),
    Duration(hours: 1),
    Duration(hours: 2),
  ];

  /// Kanały, w których najwyższa średnia jest wynikiem.
  late final List<Channel> channels = [
    for (final channel in const [
      Channel.speed,
      Channel.power,
      Channel.cadence,
      Channel.heartRate,
    ])
      if (_recording.has(channel) &&
          (channel != Channel.cadence || _recording.activity.isPacedByCadence))
        channel,
  ];

  /// Czasy, dla których jest jakiś wynik. Tętno i prędkość z GPS
  /// w kilkanaście sekund niczego nie mówią, więc najkrótsze są tylko przy
  /// mocy.
  late final List<Duration> times = [
    for (final time in _times)
      if ((time >= const Duration(minutes: 1) ||
              _recording.has(Channel.power)) &&
          channels.any((channel) => highest(channel, time) != null))
        time,
  ];

  late final Map<Channel, RunningSums> _sums = {
    for (final channel in channels)
      channel: RunningSums([
        for (final value in _recording.valuesOf(channel))
          value.isNaN ? 0 : value,
      ]),
  };

  /// Ile sekund od początku zapisu ma pomiar tętna.
  late final RunningSums _measuredBeats = RunningSums([
    for (final value in _recording.valuesOf(Channel.heartRate))
      value.isNaN ? 0 : 1,
  ]);

  final _found = <(Channel, Duration), BestAverage?>{};

  /// Najwyższa średnia z [time]; `null`, gdy zapis jest krótszy, nie ma kanału
  /// albo tętno wszędzie ma za duże przerwy.
  BestAverage? highest(Channel channel, Duration time) =>
      _found.putIfAbsent((channel, time), () => _search(channel, time));

  BestAverage? _search(Channel channel, Duration time) {
    final sums = _sums[channel];
    final length = time.inSeconds;
    if (sums == null || length == 0) return null;
    BestAverage? best;
    for (var from = 0; from + length <= sums.length; from++) {
      final time = _countedIn(channel, from, length);
      if (time == null) continue;
      final value = sums.sum(from, from + length) / time;
      if (value <= (best?.value ?? 0)) continue;
      best = (
        range: (
          from: Duration(seconds: from),
          to: Duration(seconds: from + length),
        ),
        value: value,
      );
    }
    return best;
  }

  /// Przez ile sekund dzieli się sumę z odcinka. Pauza to czas bez pracy, więc
  /// obniża średnią, ale serce w niej biło: tętno liczy się z samego pomiaru
  /// i tylko tam, gdzie prawie go nie brakuje.
  double? _countedIn(Channel channel, int from, int length) {
    if (channel != Channel.heartRate) return length.toDouble();
    final measured = _measuredBeats.sum(from, from + length);
    return measured < length * _leastMeasured ? null : measured;
  }

  static const _leastMeasured = 0.95;

  static List<int> _distancesFor(Activity activity) => switch (activity) {
    Activity.running ||
    Activity.treadmill ||
    Activity.walking => const [400, 1000, 3000, 5000, 10000, 21097, 42195],
    Activity.cycling ||
    Activity.indoorCycling => const [1000, 5000, 10000, 20000, 40000, 100000],
    Activity.rowing => const [500, 1000, 2000, 5000, 10000],
    _ => const [],
  };

  /// Najszybsze odcinki o zwykłych długościach, które mieszczą się w zapisie.
  late final List<FastestDistance> distances = [
    for (final meters in _distancesFor(_recording.activity)) ?_fastest(meters),
  ];

  FastestDistance? _fastest(int meters) {
    if (!_recording.has(Channel.distance)) return null;
    var last = 0.0;
    final track = [
      for (final value in _recording.valuesOf(Channel.distance))
        last = value.isNaN ? last : value,
    ];
    FastestDistance? best;
    var to = 0;
    for (var from = 0; from < track.length; from++) {
      final target = track[from] + meters;
      while (to < track.length && track[to] < target) {
        to++;
      }
      if (to == track.length) break;
      // Meta wypada między pomiarami, więc ostatnia sekunda liczy się
      // częściowo.
      final step = track[to] - track[math.max(from, to - 1)];
      final seconds =
          to - from - (step > 0 ? (track[to] - target) / step : 0.0);
      // Przy równym tempie wygrywa pierwszy taki odcinek, a nie ten, który
      // jest krótszy o błąd zaokrąglenia.
      if (best != null && seconds > best.seconds - 0.001) continue;
      best = (
        meters: meters,
        range: (from: Duration(seconds: from), to: Duration(seconds: to)),
        seconds: seconds,
      );
    }
    return best;
  }
}
