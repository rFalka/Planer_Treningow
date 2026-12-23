import 'dart:math' as math;

import 'smoothing.dart';

/// Fragment sygnału o stałym poziomie.
typedef SteadySegment = ({int from, int to, double level});

/// Dzieli sygnał tak, żeby odchylenia od średnich odcinków były jak
/// najmniejsze, a odcinków nie było za dużo.
///
/// To „optimal partitioning”: dla każdego końca sprawdza każdy początek
/// ostatniego odcinka i pamięta najlepszy. Wartości mają być w skali od 0
/// do 1, bo od niej zależy, jak duży skok zaczyna nowy odcinek. Żaden odcinek
/// nie jest krótszy niż [shortest] sekund.
List<SteadySegment> steadySegments(RunningSums sums, {required int shortest}) {
  // Dłuższe zapisy liczy się rzadziej, bo czas rośnie z kwadratem długości.
  final step = math.max(2, (sums.length / 2400).ceil());
  final count = sums.length ~/ step;
  final least = math.max(1, shortest ~/ step);
  if (count < 2 * least) {
    return [(from: 0, to: sums.length, level: sums.mean(0, sums.length))];
  }
  final values = [
    for (var index = 0; index < count; index++)
      sums.mean(index * step, (index + 1) * step),
  ];
  final plain = RunningSums(values);
  final squares = RunningSums([for (final value in values) value * value]);
  // Kara za dodatkowy odcinek: skok o całą skalę musi trwać co najmniej 1 s.
  final penalty = 1 / step;
  final costs = List.filled(count + 1, double.infinity)..[0] = -penalty;
  final starts = List.filled(count + 1, 0);
  for (var end = least; end <= count; end++) {
    for (var start = 0; start <= end - least; start++) {
      final sum = plain.sum(start, end);
      final cost =
          costs[start] +
          squares.sum(start, end) -
          sum * sum / (end - start) +
          penalty;
      if (cost < costs[end]) {
        costs[end] = cost;
        starts[end] = start;
      }
    }
  }
  final segments = <SteadySegment>[];
  for (var end = count; end > 0; end = starts[end]) {
    final from = starts[end] * step;
    final to = end == count ? sums.length : end * step;
    segments.add((from: from, to: to, level: sums.mean(from, to)));
  }
  return segments.reversed.toList();
}
