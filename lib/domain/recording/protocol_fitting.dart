import 'dart:math' as math;

import '../endurance_protocol.dart';
import '../errors.dart';
import '../language.dart';
import '../time_range.dart';
import 'channel.dart';
import 'effort_signal.dart';
import 'recording.dart';
import 'smoothing.dart';

/// Protokół znaleziony w zapisie: kiedy trwał każdy odcinek i jak wyraźnie
/// go widać.
///
/// [clarity] to różnica między wysiłkiem i przerwami, od 0 do 1. Blisko zera
/// protokół do zapisu nie pasuje.
typedef FittedProtocol = ({List<TimeRange> steps, double clarity});

/// Szuka w zapisie miejsca, w którym odcinki [protocol] pasują najlepiej.
///
/// Najpierw przesuwa cały protokół po zapisie i wybiera początek, przy którym
/// wysiłek najbardziej różni się od przerw. Potem, jeśli zegarek mierzył też
/// pracę, a nie samo tętno, dociąga każdą granicę do zmiany na wykresie, bo
/// odcinki zaczyna się z kilkusekundowym spóźnieniem.
FittedProtocol fitProtocol(Recording recording, EnduranceProtocol protocol) {
  final placement = _Placement(recording, protocol.steps);
  List<int>? best;
  RunningSums? bestSums;
  var bestClarity = double.negativeInfinity;
  var hasOutput = false;
  for (final signal in EffortSignal.combined(recording)) {
    final sums = RunningSums(signal.values);
    for (var start = 0; start < recording.seconds; start++) {
      final edges = placement.edgesFrom(start);
      if (edges == null) break;
      final clarity = placement.clarityOf(edges, sums);
      if (clarity <= bestClarity) continue;
      best = edges;
      bestSums = sums;
      bestClarity = clarity;
      hasOutput = signal.hasOutput;
    }
  }
  if (best == null || bestSums == null) {
    throw ValidationException(
      tr(
        'Ten protokół jest dłuższy niż zapis.',
        'This protocol is longer than the recording.',
      ),
    );
  }
  final edges = hasOutput ? placement.adjusted(best, bestSums) : best;
  return (
    steps: [
      for (var index = 1; index < edges.length; index++)
        (
          from: Duration(seconds: edges[index - 1]),
          to: Duration(seconds: edges[index]),
        ),
    ],
    clarity: bestClarity,
  );
}

/// Układa odcinki protokołu na osi czasu zapisu.
class _Placement {
  _Placement(this._recording, this._steps)
    : _isHard = [for (final step in _steps) step.isHard] {
    if (_steps.every((step) => step.length.isTimed)) return;
    if (!_recording.has(Channel.distance)) {
      throw ValidationException(
        tr(
          'Zegarek nie zapisał dystansu, więc podaj odcinki w minutach.',
          'The watch did not record the distance, so give the intervals in '
              'minutes.',
        ),
      );
    }
    var last = 0.0;
    for (final value in _recording.valuesOf(Channel.distance)) {
      _meters.add(last = value.isNaN ? last : value);
    }
  }

  final Recording _recording;
  final List<ProtocolStep> _steps;
  final List<bool> _isHard;

  /// Droga od początku zapisu w każdej sekundzie; pusta, gdy protokół podaje
  /// same czasy.
  final _meters = <double>[];

  /// O tyle sekund protokół może wystawać poza zapis, np. gdy zegarek
  /// zatrzymano chwilę przed końcem.
  static const _overhang = 20;

  /// Granice odcinków, gdy pierwszy zaczyna się w sekundzie [start]; `null`,
  /// gdy protokół się nie mieści.
  List<int>? edgesFrom(int start) {
    final edges = [start];
    for (final step in _steps) {
      final from = edges.last;
      final to = switch (step.length.duration) {
        final duration? => from + duration.inSeconds,
        null => _secondAfter(from, step.length.meters!),
      };
      if (to == null || to > _recording.seconds + _overhang) return null;
      edges.add(to);
    }
    return [for (final edge in edges) math.min(edge, _recording.seconds)];
  }

  /// Sekunda, w której od [from] minęło [meters] metrów.
  int? _secondAfter(int from, int meters) {
    if (from >= _meters.length) return null;
    final target = _meters[from] + meters;
    if (_meters.last < target) return null;
    var (low, high) = (from, _meters.length - 1);
    while (low < high) {
      final middle = (low + high) ~/ 2;
      _meters[middle] < target ? low = middle + 1 : high = middle;
    }
    return low;
  }

  /// O ile średnio mocniejszy był wysiłek niż przerwy, a w protokole bez
  /// przerw: niż reszta zapisu.
  double clarityOf(List<int> edges, RunningSums sums) {
    var hard = 0.0, easy = 0.0;
    var hardTime = 0, easyTime = 0;
    for (var index = 1; index < edges.length; index++) {
      final sum = sums.sum(edges[index - 1], edges[index]);
      final time = edges[index] - edges[index - 1];
      if (_isHard[index - 1]) {
        hard += sum;
        hardTime += time;
      } else {
        easy += sum;
        easyTime += time;
      }
    }
    if (easyTime == 0) {
      easy = sums.sum(0, sums.length) - hard;
      easyTime = sums.length - hardTime;
    }
    if (hardTime == 0 || easyTime == 0) return 0;
    return hard / hardTime - easy / easyTime;
  }

  /// Tyle sekund granica może się odsunąć od planu.
  static const _reach = 90;

  /// Ile kosztuje sekunda różnicy między odcinkiem i planem. Bez kary odcinek
  /// rozciągałby się po każdym drobnym wahaniu.
  static const _stretchCost = 0.3;

  /// Przesuwa granice tak, żeby wysiłek obejmował mocne sekundy, a przerwa
  /// lekkie, ale długości odcinków zostały blisko planu.
  ///
  /// To programowanie dynamiczne: dla każdego możliwego przesunięcia końca
  /// odcinka pamięta najlepsze przesunięcie jego początku.
  List<int> adjusted(List<int> edges, RunningSums sums) {
    if (!_isHard.contains(false)) return edges;
    final middle = _middleLevel(edges, sums);
    // Suma tego, o ile sygnał jest powyżej środka, od początku do sekundy.
    double above(int second) => sums.sum(0, second) - middle * second;
    int at(int edge, int shift) =>
        (edge + shift - _reach).clamp(0, _recording.seconds);

    const count = 2 * _reach + 1;
    var scores = List.filled(count, 0.0);
    final origins = <List<int>>[];
    for (final (index, isHard) in _isHard.indexed) {
      final planned = edges[index + 1] - edges[index];
      final limit = (planned * 0.2).round().clamp(5, 30);
      final starts = [
        for (var shift = 0; shift < count; shift++)
          above(at(edges[index], shift)),
      ];
      final next = List.filled(count, double.negativeInfinity);
      final origin = List.filled(count, 0);
      for (var end = 0; end < count; end++) {
        final total = above(at(edges[index + 1], end));
        for (
          var start = math.max(0, end - limit);
          start <= math.min(count - 1, end + limit);
          start++
        ) {
          final gain = total - starts[start];
          final score =
              scores[start] +
              (isHard ? gain : -gain) -
              _stretchCost * (end - start).abs();
          if (score > next[end]) {
            next[end] = score;
            origin[end] = start;
          }
        }
      }
      scores = next;
      origins.add(origin);
    }
    var shift = 0;
    for (var index = 1; index < count; index++) {
      if (scores[index] > scores[shift]) shift = index;
    }
    final moved = [at(edges.last, shift)];
    for (var index = origins.length - 1; index >= 0; index--) {
      shift = origins[index][shift];
      moved.add(at(edges[index], shift));
    }
    return moved.reversed.toList();
  }

  /// Poziom w połowie między wysiłkiem i przerwami.
  double _middleLevel(List<int> edges, RunningSums sums) {
    double average(bool isHard) {
      var sum = 0.0;
      var time = 0;
      for (final (index, value) in _isHard.indexed) {
        if (value != isHard) continue;
        sum += sums.sum(edges[index], edges[index + 1]);
        time += edges[index + 1] - edges[index];
      }
      return time == 0 ? 0 : sum / time;
    }

    return (average(true) + average(false)) / 2;
  }
}
