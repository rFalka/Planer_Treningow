import 'dart:math' as math;

import '../../domain/formatting.dart';
import '../../domain/heart_rate_track.dart';
import '../../domain/heart_rate_zones.dart';
import '../../domain/recording/activity.dart';
import '../../domain/recording/smoothing.dart';
import '../../domain/time_range.dart';
import '../formatting.dart' show formatClock, formatSigned;

/// Oś pionowa wykresu: zakres, podpisy i linie siatki.
abstract class ValueAxis {
  const ValueAxis();

  /// Czy [value] znaczy, że nic nie zmierzono.
  bool isMissing(num value) => value.isNaN;

  /// Najniższa i najwyższa wartość na wykresie, na którym widać [visible].
  (double low, double high) rangeOf(List<num> visible);

  /// Wartości z linią siatki; mieści się [fitting] podpisów.
  List<double> ticks(double low, double high, int fitting);

  String label(double value);

  /// Najdłuższy podpis; zostawia się na niego miejsce.
  String get widest => '000';

  /// Czy podpisać też najniższą i najwyższą wartość.
  bool get labelsEdges => false;

  /// Nazwane części osi, np. strefy, podpisane z prawej strony.
  List<({double from, double to, String name})> get bands => const [];
}

/// Tętno. Liniami siatki są granice stref, a bez nich i na mocno
/// przybliżonym wykresie okrągłe liczby.
class HeartRateAxis extends ValueAxis {
  const HeartRateAxis([this.zones]);

  final HeartRateZones? zones;

  @override
  bool isMissing(num value) => value == HeartRateTrack.missing || value.isNaN;

  @override
  (double, double) rangeOf(List<num> visible) {
    if (visible.isEmpty) return (60, 180);
    final low = (visible.reduce(math.min) / 10).floor() * 10.0;
    final high = (visible.reduce(math.max) / 10).ceil() * 10.0;
    return (low, math.max(high, low + 20));
  }

  @override
  List<double> ticks(double low, double high, int fitting) {
    final limits = [
      if (zones case final zones?)
        for (final limit in [...zones.starts, zones.max])
          if (limit > low && limit < high) limit.toDouble(),
    ];
    return limits.length > 1
        ? limits
        : _roundTicks(low, high, math.min(4, fitting));
  }

  @override
  String label(double value) => '${value.round()}';

  @override
  bool get labelsEdges => true;

  @override
  List<({double from, double to, String name})> get bands => [
    if (zones case final zones?)
      for (var zone = 1; zone <= HeartRateZones.count; zone++)
        (
          from: zones.starts[zone - 1].toDouble(),
          to: zone == HeartRateZones.count
              ? double.infinity
              : zones.starts[zone].toDouble(),
          name: 'Z$zone',
        ),
  ];

  @override
  bool operator ==(Object other) =>
      other is HeartRateAxis && other.zones == zones;

  @override
  int get hashCode => zones.hashCode;
}

/// Zwykła wielkość z okrągłymi podpisami, np. waty albo metry.
class PlainAxis extends ValueAxis {
  const PlainAxis({this.digits = 0, this.least = 10});

  /// Miejsca po przecinku w podpisach.
  final int digits;

  /// Najmniejsza rozpiętość osi, żeby drobne wahania nie wyglądały jak góry.
  final double least;

  @override
  (double, double) rangeOf(List<num> visible) => _spread(visible, least);

  @override
  List<double> ticks(double low, double high, int fitting) =>
      _roundTicks(low, high, math.min(4, fitting));

  @override
  String label(double value) =>
      digits == 0 ? '${value.round()}' : formatDecimals(value, digits);

  @override
  String get widest => digits == 0 ? '0000' : '0${label(0)}';

  @override
  bool operator ==(Object other) =>
      other is PlainAxis && other.digits == digits && other.least == least;

  @override
  int get hashCode => Object.hash(digits, least);
}

/// Prędkość, a w biegu tempo: wyżej jest zawsze szybciej, więc wykres tempa
/// czyta się tak samo jak wykres mocy.
class SpeedAxis extends ValueAxis {
  const SpeedAxis(this.unit);

  final SpeedUnit unit;

  @override
  (double, double) rangeOf(List<num> visible) => _spread(visible, 0.5);

  @override
  List<double> ticks(double low, double high, int fitting) {
    if (!unit.isPace) {
      return [
        for (final value in _roundTicks(
          low * 3.6,
          high * 3.6,
          math.min(4, fitting),
        ))
          unit.metersPerSecond(value),
      ];
    }
    // Najpierw okrągłe tempa, a dokładniejsze tylko tam, gdzie jest miejsce.
    final space = (high - low) / math.min(5, fitting);
    final chosen = <double>[];
    for (final step in const [300, 120, 60, 30, 15, 5]) {
      for (var pace = step; pace <= 1800; pace += step) {
        final speed = unit.metersPerSecond(pace.toDouble());
        if (speed < low || speed > high) continue;
        if (chosen.any((other) => (other - speed).abs() < space)) continue;
        chosen.add(speed);
      }
    }
    return chosen;
  }

  @override
  String label(double value) => unit.isPace
      ? formatClock(Duration(seconds: (unit.meters / value).round()))
      : formatNumber((value * 36).round() / 10);

  @override
  String get widest => unit.isPace ? '00:00' : '000';

  @override
  bool operator ==(Object other) => other is SpeedAxis && other.unit == unit;

  @override
  int get hashCode => unit.hashCode;
}

/// O ile procent więcej albo mniej niż na początku. Zero jest zawsze widoczne.
class PercentAxis extends ValueAxis {
  const PercentAxis();

  @override
  (double, double) rangeOf(List<num> visible) {
    final low = visible.fold<num>(0, math.min);
    final high = visible.fold<num>(8, math.max);
    return ((low / 2).floor() * 2.0, (high / 2).ceil() * 2.0);
  }

  @override
  List<double> ticks(double low, double high, int fitting) {
    final step = const [2, 5, 10, 20, 50].firstWhere(
      (step) => (high - low) / step <= math.min(5, fitting),
      orElse: () => 100,
    );
    return [
      for (var index = (low / step).ceil(); index * step <= high; index++)
        (index * step).toDouble(),
    ];
  }

  /// Np. „+5%”.
  @override
  String label(double value) => '${formatSigned(value.round())}%';

  @override
  String get widest => '+00%';
}

/// Zakres bez pojedynczych skoków, które spłaszczyłyby całą resztę, z małym
/// zapasem u góry i u dołu.
(double, double) _spread(List<num> visible, double least) {
  if (visible.isEmpty) return (0, least);
  final values = [for (final value in visible) value.toDouble()];
  final low = percentile(values, 0.005);
  final high = percentile(values, 0.995);
  final middle = (low + high) / 2;
  final reach = math.max(high - low, least) * 0.55;
  // Zero to zwykle postój i nic nie może być poniżej.
  return (
    low >= 0 ? math.max(0, middle - reach) : middle - reach,
    middle + reach,
  );
}

/// Najwyżej [fitting] okrągłych wartości między [low] i [high].
List<double> _roundTicks(double low, double high, int fitting) {
  final rough = (high - low) / math.max(1, fitting);
  final scale = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
  final step = [
    1,
    2,
    2.5,
    5,
    10,
  ].map((factor) => factor * scale).firstWhere((step) => step >= rough * 0.999);
  return [
    for (var index = (low / step).ceil(); index * step <= high; index++)
      index * step,
  ];
}

/// Oś pozioma: co oznacza sekunda na wykresie i jak ją podpisać.
abstract class PositionAxis {
  const PositionAxis();

  /// Podpis na osi, która pokazuje [window].
  String label(Duration position, TimeRange window);

  /// Możliwe odstępy między podpisami, od najmniejszego.
  List<int> get steps;

  /// Najdłuższy podpis na osi, która pokazuje [window].
  String widest(TimeRange window) => label(window.to, window);
}

/// Czas od początku.
class TimeAxis extends PositionAxis {
  const TimeAxis();

  /// Na całym dniu w górach pełne minuty i sekundy zlewałyby się w jeden
  /// napis, więc zostają same godziny.
  @override
  String label(Duration position, TimeRange window) =>
      _isLong(window) && position.inSeconds % 3600 == 0
      ? '${position.inHours} h'
      : formatClock(position);

  static bool _isLong(TimeRange window) =>
      window.to >= const Duration(minutes: 100);

  @override
  List<int> get steps => const [
    5,
    10,
    15,
    30,
    60,
    120,
    300,
    600,
    900,
    1200,
    1800,
    3600,
    7200,
    14400,
  ];

  @override
  String widest(TimeRange window) => !_isLong(window)
      ? '00:00'
      : window.length > const Duration(hours: 4)
      ? '00 h'
      : '0:00:00';
}

/// Droga od początku; jedna „sekunda” to [metersPerStep] metrów.
class DistanceAxis extends PositionAxis {
  const DistanceAxis({required this.metersPerStep});

  final int metersPerStep;

  @override
  String label(Duration position, TimeRange window) =>
      formatDistance(position.inSeconds * metersPerStep);

  @override
  List<int> get steps => [
    for (final meters in const [
      100,
      200,
      500,
      1000,
      2000,
      5000,
      10000,
      20000,
      50000,
    ])
      if (meters >= metersPerStep) meters ~/ metersPerStep,
  ];
}
