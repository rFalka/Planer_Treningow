import 'dart:math' as math;
import 'dart:typed_data';

import 'smoothing.dart';

/// Fragment sygnału o stałym poziomie.
typedef SteadySegment = ({int from, int to, double level});

/// Dzieli sygnał tak, żeby odchylenia od średnich odcinków były jak
/// najmniejsze, a odcinków nie było za dużo.
///
/// To „optimal partitioning”: dla każdego końca sprawdza początki ostatniego
/// odcinka i pamięta najlepszy. Początki, które już nigdy nie wygrają,
/// odpadają (metoda PELT, Killick i in. 2012), więc wynik jest dokładny,
/// a liczenie dużo krótsze. Wartości mają być w skali od 0 do 1, bo od niej
/// zależy, jak duży skok zaczyna nowy odcinek. Żaden odcinek nie jest krótszy
/// niż [shortest] sekund.
List<SteadySegment> steadySegments(RunningSums sums, {required int shortest}) {
  // Dłuższe zapisy liczy się rzadziej, bo czas rośnie szybciej niż długość.
  final step = math.max(2, (sums.length / 2400).ceil());
  final count = sums.length ~/ step;
  final least = math.max(1, shortest ~/ step);
  if (count < 2 * least) {
    return [(from: 0, to: sums.length, level: sums.mean(0, sums.length))];
  }
  // Sumy wartości i ich kwadratów od początku, wprost w tablicach, bo to
  // najczęściej powtarzany rachunek w całej analizie.
  final plain = Float64List(count + 1), squares = Float64List(count + 1);
  for (var index = 0; index < count; index++) {
    final value = sums.mean(index * step, (index + 1) * step);
    plain[index + 1] = plain[index] + value;
    squares[index + 1] = squares[index] + value * value;
  }

  /// Suma kwadratów odchyleń od średniej we fragmencie.
  double spread(int from, int to) {
    final sum = plain[to] - plain[from];
    return squares[to] - squares[from] - sum * sum / (to - from);
  }

  // Kara za dodatkowy odcinek: skok o całą skalę musi trwać co najmniej 1 s.
  final penalty = 1 / step;
  final costs = Float64List(count + 1)
    ..fillRange(0, count + 1, double.infinity)
    ..[0] = -penalty;
  final starts = List.filled(count + 1, 0);
  // Początki, które jeszcze mogą wygrać, i koniec, od którego już nie mogą.
  var open = <({int start, int until})>[];
  for (var end = least; end <= count; end++) {
    open.add((start: end - least, until: count + 1));
    for (final (:start, until: _) in open) {
      final cost = costs[start] + spread(start, end) + penalty;
      if (cost < costs[end]) {
        costs[end] = cost;
        starts[end] = start;
      }
    }
    open = [
      for (final (:start, :until) in open)
        if (end + 1 < until)
          (
            start: start,
            until: costs[start] + spread(start, end) >= costs[end]
                ? math.min(until, end + least)
                : until,
          ),
    ];
  }
  final segments = <SteadySegment>[];
  for (var end = count; end > 0; end = starts[end]) {
    final from = starts[end] * step;
    final to = end == count ? sums.length : end * step;
    segments.add((from: from, to: to, level: sums.mean(from, to)));
  }
  return segments.reversed.toList();
}
