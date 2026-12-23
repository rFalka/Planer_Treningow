import 'dart:math' as math;

import 'channel.dart';
import 'recording.dart';
import 'smoothing.dart';

/// Moc z całego treningu.
class PowerSummary {
  PowerSummary._(this._watts);

  /// `null`, gdy zegarek nie mierzył mocy.
  static PowerSummary? of(Recording recording) {
    final watts = recording.measured(Channel.power, recording.whole).toList();
    return watts.isEmpty ? null : PowerSummary._(watts);
  }

  /// Moc w kolejnych sekundach, bez pauz.
  final List<double> _watts;

  late final double average =
      _watts.reduce((sum, value) => sum + value) / _watts.length;

  /// Praca w kilodżulach.
  double get kilojoules => average * _watts.length / 1000;

  static const _window = 30;

  /// Moc znormalizowana: równa moc, która zmęczyłaby tak samo jak ta zmienna.
  ///
  /// Sposób Coggana: średnia krocząca z 30 s, czwarta potęga, średnia
  /// i pierwiastek czwartego stopnia. `null` przy zapisie krótszym niż
  /// 10 min, bo wtedy wynik niewiele mówi.
  late final double? normalized = () {
    if (_watts.length < const Duration(minutes: 10).inSeconds) return null;
    final sums = RunningSums(_watts);
    var sum = 0.0, count = 0;
    for (var end = _window; end <= _watts.length; end++) {
      sum += math.pow(sums.mean(end - _window, end), 4);
      count++;
    }
    return math.pow(sum / count, 1 / 4).toDouble();
  }();

  /// Zmienność: moc znormalizowana do średniej. 1 to zupełnie równa jazda.
  double? get variability => switch (normalized) {
    final normalized? when average > 0 => normalized / average,
    _ => null,
  };
}
