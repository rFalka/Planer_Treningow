import 'dart:math' as math;

/// Sumy narastające: średnia z dowolnego fragmentu bez dodawania go od nowa.
class RunningSums {
  RunningSums(List<double> values)
    : _sums = List.filled(values.length + 1, 0.0) {
    for (final (index, value) in values.indexed) {
      _sums[index + 1] = _sums[index] + value;
    }
  }

  final List<double> _sums;

  int get length => _sums.length - 1;

  /// Suma od [from] do [to], bez tej ostatniej; poza zapisem liczy się zero.
  double sum(int from, int to) =>
      _sums[to.clamp(0, length)] - _sums[from.clamp(0, length)];

  double mean(int from, int to) {
    final (first, last) = (from.clamp(0, length), to.clamp(0, length));
    return last <= first ? 0 : sum(first, last) / (last - first);
  }
}

/// Średnia z [width] wartości wokół każdej.
List<double> smoothed(List<double> values, int width) {
  final sums = RunningSums(values);
  final reach = width ~/ 2;
  return [
    for (var index = 0; index < values.length; index++)
      sums.mean(index - reach, index + reach + 1),
  ];
}

/// Środkowa z [width] wartości wokół każdej; pojedynczych skoków nie widać.
///
/// Przy brzegach zapisu bierze tyle samo wartości, tylko więcej z jednej
/// strony, bo zegarek myli się najczęściej właśnie na początku.
List<double> medians(List<double> values, int width) {
  final last = math.max(0, values.length - width);
  return [
    for (var index = 0; index < values.length; index++)
      () {
        final from = (index - width ~/ 2).clamp(0, last);
        final near = values.sublist(from, math.min(values.length, from + width))
          ..sort();
        return near[near.length ~/ 2];
      }(),
  ];
}

/// Nachylenie prostej dopasowanej do wartości od [from] do [to] kroków od
/// każdej z nich; poza zapisem powtarza się wartość skrajna.
List<double> slopes(List<double> values, int from, int to) {
  final middle = (from + to) / 2;
  final steps = [for (var step = from; step <= to; step++) step - middle];
  final scale = steps.fold(0.0, (sum, step) => sum + step * step);
  final last = values.length - 1;
  return [
    for (var index = 0; index < values.length; index++)
      () {
        var sum = 0.0;
        for (var step = from; step <= to; step++) {
          sum += steps[step - from] * values[(index + step).clamp(0, last)];
        }
        return sum / scale;
      }(),
  ];
}

/// Wartość, od której mniejsza jest część [share] wszystkich.
double percentile(List<double> values, double share) {
  final sorted = [...values]..sort();
  final position = share * (sorted.length - 1);
  final low = position.floor();
  final high = math.min(low + 1, sorted.length - 1);
  return sorted[low] + (sorted[high] - sorted[low]) * (position - low);
}
