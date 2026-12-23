import '../heart_rate_analysis.dart';
import '../time_range.dart';
import 'channel.dart';
import 'efficiency.dart';
import 'recording.dart';

/// Ile uderzeń serca kosztuje ta sama praca w kolejnych minutach długiego,
/// równego wysiłku.
///
/// Punktem odniesienia jest 10 minut od chwili, w której tętno się ustaliło.
/// Koszt 1,05 znaczy, że ta sama praca wymaga o 5% więcej uderzeń. Im później
/// to następuje, tym lepsza wytrzymałość; opis i źródła są
/// w `docs/analiza-fit.md`.
class HeartCost {
  HeartCost._(this._recording, this._efficiency, this._effort);

  /// `null`, gdy wysiłek był za krótki, przerywany albo zbyt zmienny, żeby
  /// porównywać jego części.
  static HeartCost? of(
    Recording recording,
    Efficiency efficiency,
    TimeRange effort,
  ) {
    if (effort.length < shortestEffort) return null;
    final cost = HeartCost._(recording, efficiency, effort);
    if (cost._start == null) return null;
    final known = cost.points.where((point) => point.cost != null).length;
    return known * 2 < cost.points.length ? null : cost;
  }

  /// Po ustaleniu tętna i odcinku odniesienia musi zostać jeszcze co
  /// najmniej 20 min.
  static const shortestEffort = Duration(minutes: 40);

  /// Z tylu minut liczy się jeden punkt.
  static const _window = Duration(minutes: 10);
  static const _step = Duration(minutes: 1);

  /// Koszt, od którego widać zmęczenie, i ten, poniżej którego już nie wolno
  /// wrócić.
  static const _raised = 1.05;
  static const _settled = 1.03;

  final Recording _recording;
  final Efficiency _efficiency;
  final TimeRange _effort;

  ({double beats, double output})? _averageIn(TimeRange range) => switch ((
    _recording.average(Channel.heartRate, range),
    _efficiency.outputIn(range),
  )) {
    (final beats?, final output?) when output > 0 => (
      beats: beats,
      output: output,
    ),
    _ => null,
  };

  /// Początek, z którym porównuje się resztę.
  late final TimeRange _first = (
    from: _effort.from + HeartRateDrift.settling,
    to: _effort.from + HeartRateDrift.settling + _window,
  );

  late final ({double beats, double output})? _start = _averageIn(_first);

  /// Koszt w kolejnych minutach; `null` tam, gdzie praca była zbyt inna niż
  /// na początku. Punkt leży w środku swoich 10 minut.
  late final List<({Duration moment, double? cost})> points = [
    for (var from = _first.from; from + _window <= _effort.to; from += _step)
      (moment: from + _window ~/ 2, cost: _costFrom(from)),
  ];

  double? _costFrom(Duration from) {
    final start = _start!;
    final now = _averageIn((from: from, to: from + _window));
    if (now == null ||
        (now.output / start.output - 1).abs() > Efficiency.mostDifferent) {
      return null;
    }
    return now.beats / start.beats * start.output / now.output;
  }

  /// Od kiedy ta sama praca kosztuje co najmniej 5% więcej i już nie wraca do
  /// poziomu z początku; `null`, gdy do końca to nie nastąpiło.
  late final Duration? risesFrom = () {
    Duration? moment;
    for (final (moment: time, :cost) in points) {
      if (cost == null) continue;
      if (cost < _settled) moment = null;
      if (cost >= _raised) moment ??= time;
    }
    return moment;
  }();

  /// Koszt pod koniec: ostatni, który da się porównać z początkiem.
  late final double last = points
      .lastWhere((point) => point.cost != null)
      .cost!;

  /// Najwyższy koszt w całym wysiłku.
  late final double highest = points
      .map((point) => point.cost)
      .nonNulls
      .reduce((a, b) => a > b ? a : b);
}
