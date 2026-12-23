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
FittedProtocol fitProtocol(Recording recording, EnduranceProtocol protocol) =>
    _fit(recording, protocol.steps) ??
    (throw ValidationException(
      tr(
        'Ten protokół jest dłuższy niż zapis.',
        'This protocol is longer than the recording.',
      ),
    ));

/// Zrobiony odcinek protokołu: jego numer i miejsce w zapisie.
typedef PlacedStep = ({int step, TimeRange range});

/// Protokół z planu w zapisie, który może nie obejmować całego: zegarek
/// włączono dopiero w trakcie rozgrzewki, zatrzymano przed rozchodzeniem albo
/// trening skończono wcześniej.
///
/// Przesuwa plan po zapisie i pozwala mu wystawać z obu stron. Wygrywa
/// miejsce, w którym wysiłek najbardziej różni się od przerw, a jednocześnie
/// zapis obejmuje jak najwięcej planu. Urwany odcinek liczy się tyle, ile
/// trwał.
({List<PlacedStep> steps, double clarity}) placeProtocol(
  Recording recording,
  EnduranceProtocol protocol,
) {
  final placement = _Placement(recording, protocol.steps);
  _Covered? best;
  RunningSums? bestSums;
  var bestScore = double.negativeInfinity;
  var bestClarity = 0.0;
  var hasOutput = false;
  for (final signal in EffortSignal.combined(recording)) {
    final sums = RunningSums(signal.values);
    for (final start in placement.starts) {
      final covered = placement.coveredFrom(start);
      if (covered == null) continue;
      final clarity = placement.clarityOf(
        covered.edges,
        sums,
        first: covered.first,
      );
      // Bez przerw nie ma z czym porównać wysiłku, więc liczy się głównie to,
      // ile planu objął zapis.
      final score = placement.hasContrast
          ? clarity * covered.share
          : covered.share + clarity / 100;
      if (score <= bestScore) continue;
      best = covered;
      bestSums = sums;
      bestScore = score;
      bestClarity = clarity;
      hasOutput = signal.hasOutput;
    }
  }
  if (best == null || bestSums == null) {
    throw ValidationException(
      tr(
        'Zapis jest krótszy niż pierwszy odcinek protokołu.',
        'The recording is shorter than the first interval of the protocol.',
      ),
    );
  }
  final (:first, :edges, share: _) = best;
  final moved = hasOutput
      ? placement.adjusted(edges, bestSums, first: first)
      : edges;
  return (
    steps: [
      for (var index = 1; index < moved.length; index++)
        if (moved[index] > moved[index - 1])
          (
            step: first + index - 1,
            range: (
              from: Duration(seconds: moved[index - 1]),
              to: Duration(seconds: moved[index]),
            ),
          ),
    ],
    clarity: bestClarity,
  );
}

/// Część protokołu, którą obejmuje zapis: numer pierwszego odcinka, granice
/// w sekundach i udział w czasie całego planu.
typedef _Covered = ({int first, List<int> edges, double share});

/// Dopasowanie samych odcinków [steps]; `null`, gdy są dłuższe niż zapis.
FittedProtocol? _fit(Recording recording, List<ProtocolStep> steps) {
  final placement = _Placement(recording, steps);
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
  if (best == null || bestSums == null) return null;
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

  /// Czy plan ma i wysiłek, i przerwy.
  bool get hasContrast => _isHard.contains(true) && _isHard.contains(false);

  /// Sekundy zapisu, w których plan mógł się zacząć. Ujemne znaczą, że
  /// zegarek włączono już w trakcie; przy dystansie nie wiadomo wtedy, ile
  /// metrów było wcześniej.
  Iterable<int> get starts sync* {
    final before = _meters.isEmpty ? _plannedEdges.last : 0;
    for (var start = -before; start < _recording.seconds; start++) {
      yield start;
    }
  }

  /// Granice odcinków planu od jego początku; przy dystansie puste.
  late final List<int> _plannedEdges = [
    0,
    if (_meters.isEmpty)
      for (var index = 0, sum = 0; index < _steps.length; index++)
        sum += _steps[index].length.duration!.inSeconds,
  ];

  /// Krótszy kawałek odcinka to raczej spóźnione zatrzymanie zegarka.
  static const _shortestPart = 10;

  /// Odcinki, które obejmuje zapis, gdy plan zaczął się w sekundzie [start];
  /// `null`, gdy nie ma wśród nich ani jednego całego wysiłku.
  _Covered? coveredFrom(int start) {
    final planned = _meters.isEmpty
        ? [for (final edge in _plannedEdges) start + edge]
        : _measuredEdgesFrom(start);
    int? first;
    final edges = <int>[];
    var hasWork = false;
    for (var index = 0; index + 1 < planned.length; index++) {
      final from = math.max(0, planned[index]);
      final to = math.min(_recording.seconds, planned[index + 1]);
      final isWhole = from == planned[index] && to == planned[index + 1];
      if (to - from < (isWhole ? 1 : _shortestPart)) continue;
      if (first == null) {
        first = index;
        edges.add(from);
      }
      edges.add(to);
      hasWork |= isWhole && _steps[index].role == StepRole.work;
    }
    if (first == null || !hasWork) return null;
    return (
      first: first,
      edges: edges,
      share: (edges.last - edges.first) / (planned.last - planned.first),
    );
  }

  /// Granice odcinków podanych w metrach. Ostatni może być urwany.
  List<int> _measuredEdgesFrom(int start) {
    final edges = [start];
    for (final step in _steps) {
      final to = switch (step.length.duration) {
        final duration? => edges.last + duration.inSeconds,
        null => _secondAfter(edges.last, step.length.meters!),
      };
      edges.add(to ?? _recording.seconds + 1);
      if (to == null) break;
    }
    return edges;
  }

  /// O ile średnio mocniejszy był wysiłek niż przerwy, a w protokole bez
  /// przerw: niż reszta zapisu. [first] to numer odcinka przy pierwszej
  /// granicy.
  double clarityOf(List<int> edges, RunningSums sums, {int first = 0}) {
    var hard = 0.0, easy = 0.0;
    var hardTime = 0, easyTime = 0;
    for (var index = 1; index < edges.length; index++) {
      final sum = sums.sum(edges[index - 1], edges[index]);
      final time = edges[index] - edges[index - 1];
      if (_isHard[first + index - 1]) {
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
  /// odcinka pamięta najlepsze przesunięcie jego początku. [first] to numer
  /// odcinka przy pierwszej granicy.
  List<int> adjusted(List<int> edges, RunningSums sums, {int first = 0}) {
    final isHard = _isHard.sublist(first, first + edges.length - 1);
    if (!isHard.contains(true) || !isHard.contains(false)) return edges;
    final middle = _middleLevel(edges, sums, isHard);
    // Suma tego, o ile sygnał jest powyżej środka, od początku do sekundy.
    double above(int second) => sums.sum(0, second) - middle * second;
    int at(int edge, int shift) =>
        (edge + shift - _reach).clamp(0, _recording.seconds);

    const count = 2 * _reach + 1;
    var scores = List.filled(count, 0.0);
    final origins = <List<int>>[];
    for (final (index, hard) in isHard.indexed) {
      // Skrajny lekki odcinek graniczy z czymś równie lekkim, więc na wykresie
      // nie widać, gdzie się zaczął albo skończył. Zostaje tak długi jak
      // w planie.
      final isVague = !hard && (index == 0 || index == isHard.length - 1);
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
          final gain = isVague ? 0 : total - starts[start];
          final score =
              scores[start] +
              (hard ? gain : -gain) -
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
    // Przy remisie granica zostaje tam, gdzie była.
    var shift = _reach;
    for (var index = 0; index < count; index++) {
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
  double _middleLevel(List<int> edges, RunningSums sums, List<bool> isHard) {
    double average(bool hard) {
      var sum = 0.0;
      var time = 0;
      for (final (index, value) in isHard.indexed) {
        if (value != hard) continue;
        sum += sums.sum(edges[index], edges[index + 1]);
        time += edges[index + 1] - edges[index];
      }
      return time == 0 ? 0 : sum / time;
    }

    return (average(true) + average(false)) / 2;
  }
}
