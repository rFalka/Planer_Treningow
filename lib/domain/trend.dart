import 'dart:math' as math;

/// Punkt na wykresie: kiedy i ile.
typedef TrendPoint = ({double x, double y});

/// Prosta najlepiej dopasowana do punktów i to, jak daleko od niej leżą.
class Trend {
  Trend._(this._points, this.slope, this._middle, this._spread);

  /// Dopasowana metodą najmniejszych kwadratów; `null`, gdy punkty nie leżą
  /// w co najmniej dwóch różnych chwilach.
  static Trend? through(Iterable<TrendPoint> points) {
    final known = [...points]..sort((a, b) => a.x.compareTo(b.x));
    if (known.isEmpty) return null;
    final x = known.fold(0.0, (sum, point) => sum + point.x) / known.length;
    final y = known.fold(0.0, (sum, point) => sum + point.y) / known.length;
    var spread = 0.0, together = 0.0;
    for (final point in known) {
      spread += (point.x - x) * (point.x - x);
      together += (point.x - x) * (point.y - y);
    }
    return spread == 0
        ? null
        : Trend._(known, together / spread, (x: x, y: y), spread);
  }

  final List<TrendPoint> _points;

  /// Zmiana na jednostkę osi poziomej.
  final double slope;

  /// Środek punktów; prosta zawsze przez niego przechodzi.
  final TrendPoint _middle;

  /// Suma kwadratów odległości punktów od środka, w poziomie.
  final double _spread;

  double at(double x) => _middle.y + slope * (x - _middle.x);

  double get _length => _points.last.x - _points.first.x;

  /// O ile prosta zmienia się od pierwszego do ostatniego punktu.
  double get change => slope * _length;

  late final double _squares = _points.fold(0, (sum, point) {
    final gap = point.y - at(point.x);
    return sum + gap * gap;
  });

  /// Odchylenie standardowe punktów od prostej.
  double get scatter => math.sqrt(_squares / _points.length);

  /// O tyle punkt różni się zwykle od prostej, sądząc po wszystkich punktach.
  ///
  /// Z kilku punktów wahania wychodzą raz za duże, raz za małe, więc nie
  /// bierze ich mniejszych niż [noise], czyli zwykły błąd takiego pomiaru.
  double usual({required double noise}) => _points.length > 2
      ? math.max(noise, math.sqrt(_squares / (_points.length - 2)))
      : noise;

  /// O tyle [change] może się różnić od zera przez przypadek, w 19 razach
  /// na 20.
  double margin({required double noise}) =>
      2 * usual(noise: noise) * _length / math.sqrt(_spread);
}
