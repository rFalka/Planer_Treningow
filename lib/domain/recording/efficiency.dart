import 'dart:math' as math;

import '../heart_rate_analysis.dart';
import '../time_range.dart';
import 'channel.dart';
import 'effort_signal.dart';
import 'elevation.dart';
import 'heart_cost.dart';
import 'recording.dart';
import 'workout_split.dart';

/// Tętno przy danym tempie albo mocy, jako punkt na wykresie. [order] rośnie
/// w trakcie treningu: to numer interwału albo połowa ciągłego wysiłku.
typedef EffortPoint = ({double output, double beats, int order});

/// Tętno względem wykonanej pracy: ile drogi, energii albo wysokości
/// przypada na jedno uderzenie serca i jak to się zmienia w trakcie.
class Efficiency {
  Efficiency._(
    this._recording,
    this._split,
    this.channel,
    this._elevation,
    this._stepMeters,
  );

  /// `null`, gdy zegarek nie mierzył tętna albo pracy.
  ///
  /// [stepMeters] to wysokość stopnia schodów.
  static Efficiency? of(
    Recording recording,
    WorkoutSplit split, {
    required double stepMeters,
    Elevation? elevation,
  }) {
    final channel = EffortSignal.outputOf(recording);
    if (channel == null ||
        !recording.has(Channel.heartRate) ||
        recording.activity.isLedByTerrain) {
      return null;
    }
    final efficiency = Efficiency._(
      recording,
      split,
      channel,
      elevation,
      stepMeters,
    );
    // Czujnik, który przez większość wysiłku pokazywał zero, nie zmierzył
    // pracy, np. moc biegowa w marszu z rękami na poręczach.
    return efficiency._average == null ||
            recording.isIdle(channel, efficiency._work)
        ? null
        : efficiency;
  }

  final Recording _recording;
  final WorkoutSplit _split;
  final Elevation? _elevation;
  final double _stepMeters;

  /// Moc, prędkość albo kroki.
  final Channel channel;

  /// Czy bieg jest przeliczony na płaski teren. Bez tego każde podejście
  /// wyglądałoby na spadek wydajności.
  bool get isFlattened => channel == Channel.speed && _flatIn != null;

  double? get _flatIn => _elevation?.flatSpeedIn(_recording.whole);

  /// Średnia praca we fragmencie, w jednostce kanału [channel].
  double? outputIn(TimeRange range) =>
      (isFlattened ? _elevation?.flatSpeedIn(range) : null) ??
      _recording.average(channel, range);

  late final List<TimeRange> _work = _split.work.isEmpty
      ? [_recording.whole]
      : _split.work;

  late final ({double output, double beats})? _average = () {
    var output = 0.0, beats = 0.0;
    var seconds = 0;
    for (final range in _work) {
      final (work, heart) = (
        outputIn(range),
        _recording.average(Channel.heartRate, range),
      );
      if (work == null || heart == null) continue;
      final time = range.length.inSeconds;
      output += work * time;
      beats += heart * time;
      seconds += time;
    }
    return seconds == 0 || output == 0
        ? null
        : (output: output / seconds, beats: beats / seconds);
  }();

  /// Średnia praca w odcinkach wysiłku, w jednostce kanału [channel].
  double get output => _average!.output;

  /// Średnie tętno w odcinkach wysiłku.
  double get beats => _average!.beats;

  /// O tyle może się różnić praca w porównywanych fragmentach. Przy większej
  /// różnicy sama zmiana tempa zmienia stosunek tętna do pracy.
  static const mostDifferent = 0.15;

  /// Praca na jedno uderzenie serca w odcinkach wysiłku.
  BeatOutput get perBeat => _perBeat(_average!.output, _average.beats);

  BeatOutput _perBeat(double output, double beats) => switch (channel) {
    Channel.power => BeatOutput.joules(output * 60 / beats),
    Channel.cadence => BeatOutput.climb(output * _stepMeters / beats),
    _ => BeatOutput.meters(output * 60 / beats),
  };

  /// Czy zmiana tętna przy tej samej pracy coś mówi. Prędkość w terenie bez
  /// czujnika mocy to za mało, bo decydują podjazdy i wiatr.
  bool get _isComparable =>
      channel != Channel.speed || _recording.activity.isPacedByEffort;

  /// O ile spadła wydajność; `null`, gdy nie da się tego uczciwie policzyć.
  late final EfficiencyChange? change = !_isComparable
      ? null
      : _split.hasIntervals
      ? _changeAcross()
      : _changeWithin();

  /// Koszt pracy w kolejnych minutach długiego wysiłku; `null`, gdy nie ma
  /// czego porównywać.
  late final HeartCost? cost = !_isComparable || _split.hasIntervals
      ? null
      : HeartCost.of(_recording, this, _work.single);

  /// Od drugiego interwału do ostatniego, bo pierwszy zaczyna się z niższego
  /// tętna. Interwały muszą być podobnej długości.
  EfficiencyChange? _changeAcross() {
    final lengths = [for (final range in _work) range.length.inSeconds];
    final longest = lengths.reduce(math.max);
    if (_work.length < 3 || lengths.any((time) => time * 4 < longest * 3)) {
      return null;
    }
    return _changeBetween(
      _effortIn(_work[1]),
      _effortIn(_work.last),
      intervals: _work.length,
    );
  }

  /// Praca z całego interwału i tętno z jego drugiej połowy, gdy serce już
  /// dogoniło wysiłek.
  ({double output, double beats})? _effortIn(TimeRange range) {
    final output = outputIn(range);
    final beats = _recording.average(Channel.heartRate, (
      from: range.from + range.length ~/ 2,
      to: range.to,
    ));
    return output == null || beats == null || output == 0
        ? null
        : (output: output, beats: beats);
  }

  /// Druga połowa ciągłego wysiłku do pierwszej, od 10. minuty.
  EfficiencyChange? _changeWithin() {
    final (:from, :to) = _work.single;
    if (to - from < HeartRateDrift.shortestEffort) return null;
    final start = from + HeartRateDrift.settling;
    final middle = start + (to - start) ~/ 2;
    ({double output, double beats})? averages(TimeRange range) {
      final output = outputIn(range);
      final beats = _recording.average(Channel.heartRate, range);
      return output == null || beats == null || output == 0
          ? null
          : (output: output, beats: beats);
    }

    return _changeBetween(
      averages((from: start, to: middle)),
      averages((from: middle, to: to)),
    );
  }

  EfficiencyChange? _changeBetween(
    ({double output, double beats})? from,
    ({double output, double beats})? to, {
    int? intervals,
  }) =>
      from == null ||
          to == null ||
          (to.output / from.output - 1).abs() > mostDifferent
      ? null
      : EfficiencyChange(
          from: _perBeat(from.output, from.beats),
          to: _perBeat(to.output, to.beats),
          extraBeats: to.beats - from.beats * to.output / from.output,
          intervals: intervals,
        );

  /// Tętno i praca w kolejnych interwałach albo w kolejnych minutach
  /// ciągłego wysiłku.
  late final List<EffortPoint> points = [
    if (_split.hasIntervals)
      for (final (index, range) in _work.indexed)
        if (_effortIn(range) case final effort?)
          (output: effort.output, beats: effort.beats, order: index)
        else
          ...[]
    else
      ..._minutes(),
  ];

  Iterable<EffortPoint> _minutes() sync* {
    // Na początku tętno dopiero dochodzi do poziomu wysiłku.
    const start = Duration(minutes: 3);
    final (:from, :to) = _work.single;
    // Przy długim treningu punkty zlewałyby się w plamę.
    final step = Duration(minutes: ((to - from).inMinutes / 60).ceil());
    if (step == Duration.zero) return;
    final middle = from + (to - from) ~/ 2;
    for (var time = from + start; time + step <= to; time += step) {
      final range = (from: time, to: time + step);
      final output = outputIn(range);
      final beats = _recording.average(Channel.heartRate, range);
      if (output == null || beats == null || output == 0) continue;
      yield (output: output, beats: beats, order: time < middle ? 0 : 1);
    }
  }

  /// Czy praca zmieniała się na tyle, że wykres punktów coś pokaże.
  bool get isVaried {
    if (points.length < 3) return false;
    // Tempo schodów ustawia maszyna; między minutami różnią się tylko błędy
    // zegarka.
    if (channel == Channel.cadence && !_split.hasIntervals) return false;
    final outputs = [for (final point in points) point.output];
    final (low, high) = (outputs.reduce(math.min), outputs.reduce(math.max));
    return high - low >= high * 0.08;
  }
}

/// Zmiana wydajności między dwoma fragmentami wysiłku.
class EfficiencyChange {
  const EfficiencyChange({
    required this.from,
    required this.to,
    required this.extraBeats,
    this.intervals,
  });

  final BeatOutput from;
  final BeatOutput to;

  /// O ile uderzeń na minutę tętno pod koniec było wyższe, niż wynikałoby
  /// z pracy i wydajności na początku.
  final double extraBeats;

  /// Z ilu interwałów pochodzi; `null` przy ciągłym wysiłku.
  final int? intervals;

  /// Zmiana w procentach; ujemna, gdy na jedno uderzenie przypada mniej
  /// pracy.
  double get percent => (to.value / from.value - 1) * 100;
}
