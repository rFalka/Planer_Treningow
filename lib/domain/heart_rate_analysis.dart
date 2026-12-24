import 'dart:math' as math;

import 'endurance_equipment.dart';
import 'endurance_progress.dart';
import 'endurance_protocol.dart';
import 'endurance_result.dart';
import 'formatting.dart';
import 'heart_rate_track.dart';
import 'heart_rate_zones.dart';
import 'intensity.dart';
import 'stair_machine.dart';
import 'time_range.dart';
import 'trend.dart';

/// Tętno w czasie jednego protokołu, rozłożone na jego odcinki.
///
/// Odcinki i ich godziny pochodzą z aplikacji, a tętno z zegarka, więc nic
/// nie trzeba zaznaczać ręcznie. Skąd wzięły się wzory i jak pewne są wyniki,
/// opisuje `docs/analiza-tetna.md`.
class HeartRateAnalysis {
  HeartRateAnalysis._(this.entry, this.track, this.zones, this.machine);

  /// `null`, gdy zegarek nic w tym protokole nie zmierzył. Bez [zones] nie ma
  /// stref, TRIMP i czasu powyżej 90%, a [machine] to schody dla wyników bez
  /// zapisanej maszyny.
  static HeartRateAnalysis? of(
    EnduranceEntry entry, {
    HeartRateZones? zones,
    StairMachine? machine,
  }) {
    final track = entry.heartRate;
    if (track == null) return null;
    final analysis = HeartRateAnalysis._(entry, track, zones, machine);
    return analysis._measured.isEmpty ? null : analysis;
  }

  final EnduranceEntry entry;
  final HeartRateTrack track;
  final HeartRateZones? zones;
  final StairMachine? machine;

  EnduranceResult get _result => entry.result;

  /// Czas od startu protokołu do jego końca na zegarze.
  late final Duration length = _result.endedAt.difference(_result.startedAt);

  /// Zmierzone tętno od [from] do [to], licząc od startu protokołu.
  Iterable<int> _between(Duration from, Duration to) =>
      track.between(_result.startedAt.add(from), _result.startedAt.add(to));

  double? _averageBetween(Duration from, Duration to) =>
      _averageOf(_between(from, to));

  static double? _averageOf(Iterable<num> values) {
    var sum = 0.0, count = 0;
    for (final value in values) {
      sum += value;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  late final List<int> _measured = _between(Duration.zero, length).toList();

  /// Tętno w kolejnych sekundach od [from] do [to], z zerem tam, gdzie
  /// zegarek nic nie zmierzył.
  List<int> beatsBetween(Duration from, Duration to) => track.secondsBetween(
    _result.startedAt.add(from),
    _result.startedAt.add(to),
  );

  /// Liczby dla fragmentu od [from] do [to]; `null` bez pomiaru.
  HeartRateRange? rangeBetween(Duration from, Duration to) {
    final values = _between(from, to).toList();
    if (values.isEmpty) return null;
    final edge = math.min(values.length, _window.inSeconds);
    return (
      average: _averageOf(values)!,
      highest: values.reduce(math.max),
      lowest: values.reduce(math.min),
      change:
          (_averageOf(values.skip(values.length - edge))! -
                  _averageOf(values.take(edge))!)
              .round(),
    );
  }

  /// Średnie tętno od rozgrzewki do końca rozchodzenia.
  late final double average = _averageOf(_measured)!;

  late final int highest = _measured.reduce(math.max);

  /// Jakiej części protokołu zegarek nie zmierzył, od 0 do 1.
  double get missingShare => length.inSeconds == 0
      ? 0
      : math.max(0, 1 - _measured.length / length.inSeconds);

  ProtocolStep? _stepOf(Lap lap) =>
      entry.exercise.protocol.steps.elementAtOrNull(lap.step);

  /// Interwały z części głównej, po kolei. Odcinki bez przerwy między nimi,
  /// np. przy zmiennym tempie, to jeden interwał.
  late final List<IntervalHeartRate> intervals = () {
    final laps = _result.laps;
    final found = <IntervalHeartRate>[];
    for (var first = 0; first < laps.length; first++) {
      final step = _stepOf(laps[first]);
      if (step?.role != StepRole.work) continue;
      var last = first;
      while (last + 1 < laps.length &&
          (_stepOf(laps[last + 1])?.continues(step) ?? false)) {
        last++;
      }
      found.add(
        _intervalFrom(
          laps.sublist(first, last + 1),
          step!.interval,
          laps.elementAtOrNull(last + 1),
        ),
      );
      first = last;
    }
    return found;
  }();

  /// Interwał [number] z odcinków [laps], po których był odcinek [next].
  IntervalHeartRate _intervalFrom(List<Lap> laps, int number, Lap? next) {
    final start = laps.first.start;
    final end = laps.last.start + laps.last.duration;
    final beats = _between(start, end).toList();
    final isRest = next != null && _stepOf(next)?.role == StepRole.recovery;
    final rest = isRest
        ? _between(next.start, next.start + next.duration)
        : const <int>[];
    return IntervalHeartRate(
      number: number,
      steps: [
        for (final step in entry.exercise.protocol.steps)
          if (step.interval == number) step,
      ],
      start: start,
      duration: end - start,
      recovery: isRest ? next.duration : null,
      average: _averageOf(beats),
      highest: beats.isEmpty ? null : beats.reduce(math.max),
      atEnd: _averageBetween((from: start, to: end).ending.from, end),
      drop: _dropAfter(dropTime, laps.last, next),
      longDrop: _dropAfter(longDropTime, laps.last, next),
      lowestAfter: rest.isEmpty ? null : rest.reduce(math.min),
      timeNearMax: _nearMax(beats),
      nearMaxAfter: _nearMaxAfter(start, end),
    );
  }

  /// Po jakim czasie od [start] do [end] tętno doszło do 90% maksymalnego;
  /// `null` bez stref i gdy nie doszło.
  Duration? _nearMaxAfter(Duration start, Duration end) {
    final zones = this.zones;
    if (zones == null) return null;
    final second = beatsBetween(
      start,
      end,
    ).indexWhere((beats) => beats >= zones.nearMax);
    return second < 0 ? null : Duration(seconds: second);
  }

  /// Czy tuż po odcinku [lap] był odpoczynek: przerwa, rozchodzenie albo
  /// koniec protokołu. Po pauzie i po powtórzeniu odcinka nie wiadomo, kiedy
  /// wysiłek naprawdę się skończył.
  bool _isFollowedByRest(Lap lap, Lap? next) =>
      next == null ||
      _stepOf(next)?.role != StepRole.work &&
          next.start - lap.start - lap.duration <= const Duration(seconds: 2);

  /// Po jakim czasie mierzy się spadek: 60 s, a gdy większość przerw jest
  /// krótsza, 30 s. `null` przy jeszcze krótszych. W jednym treningu czas
  /// jest wspólny, bo tylko wtedy da się porównać interwały.
  late final Duration? dropTime = const [
    Duration(minutes: 1),
    Duration(seconds: 30),
  ].where(_fitsInRests).firstOrNull;

  /// Drugi pomiar spadku, po 2 min; `null`, gdy przerwy są krótsze. Mówi
  /// o wydolności więcej niż spadek po minucie, a mniej zależy od tego, jak
  /// kto kończy interwał.
  late final Duration? longDropTime = const [Duration(minutes: 2)]
      .where(_fitsInRests)
      .firstOrNull;

  /// Czy co najmniej połowa przerw trwa [time].
  bool _fitsInRests(Duration time) {
    final rests = [
      for (final lap in _result.laps)
        if (_stepOf(lap)?.role == StepRole.recovery) lap.duration,
    ];
    return rests.where((rest) => rest >= time).length * 2 >= rests.length;
  }

  static const _window = Duration(seconds: 5);

  /// O ile spadło tętno po czasie [time] od końca odcinka [lap]. Obie wartości
  /// to średnie z 5 s, żeby nie decydował pojedynczy pomiar.
  int? _dropAfter(Duration? time, Lap lap, Lap? rest) {
    if (time == null || !_isFollowedByRest(lap, rest)) return null;
    final end = lap.start + lap.duration;
    if (rest != null &&
        _stepOf(rest)?.role == StepRole.recovery &&
        rest.duration < time) {
      return null;
    }
    final last = _averageBetween(end - _window, end);
    final from = end + time - const Duration(seconds: 2);
    final later = _averageBetween(from, from + _window);
    return last == null || later == null ? null : (last - later).round();
  }

  Duration? _nearMax(Iterable<int> beats) => switch (zones) {
    final zones? => Duration(
      seconds: beats.where((value) => value >= zones.nearMax).length,
    ),
    null => null,
  };

  /// Czas z tętnem od 90% maksymalnego w całym treningu; `null` bez stref.
  late final Duration? timeNearMax = _nearMax(_measured);

  /// Czas poniżej Z1 i w kolejnych strefach od Z1 do Z5; `null` bez stref.
  late final List<Duration>? timeInZones = switch (zones) {
    final zones? => () {
      final seconds = List.filled(HeartRateZones.count + 1, 0);
      for (final beats in _measured) {
        seconds[zones.zoneOf(beats)]++;
      }
      return [for (final count in seconds) Duration(seconds: count)];
    }(),
    null => null,
  };

  /// Obciążenie TRIMP według Edwardsa: minuty w strefie razy jej numer;
  /// `null` bez tętna maksymalnego.
  ///
  /// Strefy są tu zawsze co 10% tętna maksymalnego, bo do takich pasują te
  /// mnożniki. Zegarek ustawiony na próg mleczanowy ma inne granice i ten sam
  /// trening dostawałby u niego o jedną piątą mniej.
  late final double? trimp = switch (zones) {
    final zones? => () {
      final standard = HeartRateZones.fromMax(zones.max);
      final sum = _measured.fold(
        0,
        (sum, beats) => sum + standard.zoneOf(beats),
      );
      return sum / 60;
    }(),
    null => null,
  };

  /// Jaka część wysiłku zaplanowanego w strefach Z1–Z5 była poniżej, w samej
  /// strefie i powyżej, od 0 do 1; `null` bez stref i gdy plan podaje
  /// intensywność inaczej.
  late final ({double below, double inside, double above})? targetShares = () {
    final zones = this.zones;
    if (zones == null) return null;
    var below = 0, inside = 0, above = 0;
    for (final lap in _result.laps) {
      final step = _stepOf(lap);
      if (step == null || step.role != StepRole.work) continue;
      // Przy zmiennym tempie tętno nie nadąża za krótkimi odcinkami, więc
      // porównanie nic by nie mówiło.
      if (lap.duration < _shortestStage && _isPartOfChain(step)) continue;
      if (step.intensity case ZoneIntensity(:final zone)) {
        for (final beats in _between(lap.start, lap.start + lap.duration)) {
          final actual = zones.zoneOf(beats);
          if (actual < zone) below++;
          if (actual == zone) inside++;
          if (actual > zone) above++;
        }
      }
    }
    final all = below + inside + above;
    return all == 0
        ? null
        : (below: below / all, inside: inside / all, above: above / all);
  }();

  static const _shortestStage = Duration(minutes: 1);

  /// Czy interwał, do którego należy [step], ma więcej niż jeden odcinek.
  bool _isPartOfChain(ProtocolStep step) =>
      entry.exercise.protocol.steps
          .where((other) => other.interval == step.interval)
          .length >
      1;

  /// Średnie tętno w samych odcinkach wysiłku; `null`, gdy zegarek nic w nich
  /// nie zmierzył.
  late final double? workAverage = _averageOf(
    intervals.expand((interval) => _between(interval.start, interval.end)),
  );

  /// Średni spadek po [dropTime]; `null`, gdy nie ma z czego go policzyć.
  late final double? averageDrop = _averageOf(
    intervals.map((interval) => interval.drop).nonNulls,
  );

  /// Średni spadek po [longDropTime]; `null`, gdy nie ma z czego go policzyć.
  late final double? averageLongDrop = _averageOf(
    intervals.map((interval) => interval.longDrop).nonNulls,
  );

  /// Czas od 90% maksymalnego w samych interwałach; `null` bez stref.
  late final Duration? workNearMax = zones == null
      ? null
      : intervals.fold<Duration>(
          Duration.zero,
          (sum, interval) => sum + (interval.timeNearMax ?? Duration.zero),
        );

  /// O ile rośnie tętno przy tej samej pracy; `null`, gdy nie da się tego
  /// policzyć.
  late final HeartRateDrift? drift = _driftAcross() ?? _driftWithin();

  /// Interwały, które da się porównać ze sobą: takie same w planie, bez
  /// skróconych. Puste, gdy są różne albo zostały mniej niż trzy.
  late final List<IntervalHeartRate> comparable = () {
    if (intervals.isEmpty) return const <IntervalHeartRate>[];
    final first = intervals.first;
    if (!intervals.every(first.isPlannedLike)) {
      return const <IntervalHeartRate>[];
    }
    final longest = _longestInterval.duration;
    final whole = [
      for (final interval in intervals)
        if (interval.duration * 4 >= longest * 3) interval,
    ];
    return whole.length < 3 ? const <IntervalHeartRate>[] : whole;
  }();

  /// Dryf między interwałami: końcówka ostatniego do końcówki drugiego.
  /// Pierwszy zaczyna się z niższego tętna, więc zawyżałby wynik.
  HeartRateDrift? _driftAcross() {
    if (comparable.isEmpty) return null;
    final (from, to) = (comparable[1].atEnd, comparable.last.atEnd);
    return from == null || to == null
        ? null
        : HeartRateDrift(from: from, to: to, intervals: comparable.length);
  }

  IntervalHeartRate get _longestInterval =>
      intervals.reduce((a, b) => b.duration > a.duration ? b : a);

  /// Dryf w ciągłym wysiłku: druga połowa do pierwszej, licząc od 10. minuty,
  /// bo wcześniej tętno dopiero dochodzi do poziomu wysiłku.
  ///
  /// Na szlaku, basenie i w mieście tętno idzie za terenem i postojami,
  /// a nie za zmęczeniem, więc dryfu z takiego treningu nie ma.
  HeartRateDrift? _driftWithin() {
    if (intervals.isEmpty) return null;
    final effort = _longestInterval;
    // Przy zmiennym tempie i narastającym wysiłku tętno rośnie z planu.
    if (effort.steps.length > 1) return null;
    if (effort.duration < HeartRateDrift.shortestEffort) return null;
    final start = effort.start + HeartRateDrift.settling;
    if (_wobbleBetween(start, effort.end) > HeartRateDrift.mostWobble) {
      return null;
    }
    final middle = start + (effort.end - start) ~/ 2;
    final from = _averageBetween(start, middle);
    final to = _averageBetween(middle, effort.end);
    return from == null || to == null
        ? null
        : HeartRateDrift(from: from, to: to);
  }

  /// Jak mocno średnie z kolejnych minut odbiegają od prostej, czyli od
  /// równego narastania; odchylenie standardowe w uderzeniach.
  double _wobbleBetween(Duration from, Duration to) {
    const minute = Duration(minutes: 1);
    final points = [
      for (var time = from; time + minute <= to; time += minute)
        if (_averageBetween(time, time + minute) case final beats?)
          (x: time.inMinutes.toDouble(), y: beats),
    ];
    final line = Trend.through(points);
    return line == null ? 0 : line.scatter;
  }

  /// Ile pracy przypada na jedno uderzenie serca; `null` bez wyniku ze
  /// sprzętu.
  late final BeatOutput? perBeat = () {
    final beats = workAverage;
    final output = _result.output;
    if (beats == null || output == null) return null;
    return switch (_result.metric) {
      EnduranceMetric.speed => BeatOutput.meters(output * 1000 / 60 / beats),
      EnduranceMetric.split => BeatOutput.meters(500 / output * 60 / beats),
      EnduranceMetric.power => BeatOutput.joules(output * 60 / beats),
      EnduranceMetric.level => switch (entry.climb(fallback: machine)) {
        final climb? => BeatOutput.climb(
          climb.meters / (entry.workTime.inSeconds / 60) / beats,
        ),
        null => null,
      },
      null => null,
    };
  }();
}

/// Tętno w jednym interwale i w przerwie po nim.
class IntervalHeartRate {
  const IntervalHeartRate({
    required this.number,
    required this.steps,
    required this.start,
    required this.duration,
    this.recovery,
    this.average,
    this.highest,
    this.atEnd,
    this.drop,
    this.longDrop,
    this.lowestAfter,
    this.timeNearMax,
    this.nearMaxAfter,
  });

  /// Numer interwału w protokole, od 1.
  final int number;

  /// Odcinki, z których składa się w planie; zwykle jeden.
  final List<ProtocolStep> steps;

  /// Długość w planie, np. „2 min” albo „400 m + 2 min”.
  String get plannedLength => describeLength(steps);

  /// Czy [other] miał w planie takie same odcinki.
  bool isPlannedLike(IntervalHeartRate other) =>
      steps.length == other.steps.length &&
      steps.indexed.every((entry) {
        final (index, step) = entry;
        return step.length == other.steps[index].length &&
            step.intensity == other.steps[index].intensity;
      });

  /// Początek od startu protokołu.
  final Duration start;
  final Duration duration;

  /// Czas przerwy po odcinku; `null`, gdy jej nie ma.
  final Duration? recovery;

  final double? average;
  final int? highest;

  /// Średnia z ostatnich 30 s, gdy serce już dogoniło wysiłek.
  final double? atEnd;

  /// O ile uderzeń spadło tętno po [HeartRateAnalysis.dropTime]. Ujemne
  /// znaczy, że jeszcze rosło.
  final int? drop;

  /// To samo po [HeartRateAnalysis.longDropTime].
  final int? longDrop;

  /// Najniższe tętno w przerwie po odcinku.
  final int? lowestAfter;

  /// Czas z tętnem od 90% maksymalnego; `null` bez stref.
  final Duration? timeNearMax;

  /// Po jakim czasie odcinka tętno pierwszy raz doszło do 90% maksymalnego;
  /// `null`, gdy nie doszło.
  final Duration? nearMaxAfter;

  Duration get end => start + duration;

  TimeRange get range => (from: start, to: end);
}

/// Dryf tętna: o ile rośnie przy tej samej pracy.
class HeartRateDrift {
  const HeartRateDrift({required this.from, required this.to, this.intervals});

  /// Krótszy ciągły wysiłek nie zdąży pokazać dryfu.
  static const shortestEffort = Duration(minutes: 20);

  /// Tyle czasu na początku wysiłku tętno dopiero się ustala.
  static const settling = Duration(minutes: 10);

  /// Największe wahania, przy których wysiłek jest jeszcze równy.
  ///
  /// W sprawdzonych treningach na maszynach wychodziło od 0,3 do 3,9
  /// uderzenia, a na szlaku, basenie i rowerze w mieście od 6 do 22.
  static const mostWobble = 5.0;

  final double from;
  final double to;

  /// Z ilu interwałów pochodzi; `null` przy ciągłym wysiłku.
  final int? intervals;

  double get beats => to - from;
  double get percent => beats / from * 100;
}

/// Praca przypadająca na jedno uderzenie serca. Im więcej, tym wydajniej, ale
/// porównywać można tylko ten sam protokół na tym samym sprzęcie.
class BeatOutput {
  const BeatOutput.meters(this.value) : _unit = _BeatUnit.meters;
  const BeatOutput.joules(this.value) : _unit = _BeatUnit.joules;
  const BeatOutput.climb(this.value) : _unit = _BeatUnit.climb;
  const BeatOutput._(this.value, this._unit);

  final double value;
  final _BeatUnit _unit;

  /// Inna wartość w tej samej jednostce.
  BeatOutput withValue(double value) => BeatOutput._(value, _unit);

  /// Np. „1,08 m”, „75 J” albo „10,4 cm” w górę.
  String get label => switch (_unit) {
    _BeatUnit.meters => '${formatDecimals(value, 2)} m',
    _BeatUnit.joules => '${value.round()} J',
    _BeatUnit.climb => '${formatDecimals(value * 100, 1)} cm',
  };
}

enum _BeatUnit { meters, joules, climb }
