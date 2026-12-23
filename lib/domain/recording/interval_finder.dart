import 'dart:math' as math;

import '../time_range.dart';
import 'channel.dart';
import 'effort_signal.dart';
import 'recording.dart';
import 'smoothing.dart';
import 'steady_segments.dart';

/// Znajduje w zapisie powtarzany wysiłek, rozdzielony lżejszą pracą albo
/// odpoczynkiem.
///
/// Dzieli sygnał wysiłku na odcinki o stałym poziomie, a potem szuka
/// poziomu, który najlepiej oddziela mocne odcinki od lżejszych: mają być do
/// siebie podobne i wyraźnie mocniejsze od przerw. Zwykły bieg ze
/// światłami albo jazda po górach nie spełnia tych warunków i daje pustą
/// listę. Opis i sprawdzenie na prawdziwych treningach są
/// w `docs/analiza-fit.md`.
///
/// Z kanałem [by] bierze pod uwagę tylko jego, np. samo tempo.
List<TimeRange> findIntervals(Recording recording, {Channel? by}) {
  if (by != null) {
    return _bestOf(EffortSignal.from(by, recording))?.ranges ?? const [];
  }
  final together = _bestOf(EffortSignal.combined(recording));
  if (together != null) return together.ranges;
  // Gdy praca i tętno razem niczego nie pokazują, jedno z nich mogło być
  // zmierzone źle. Samo drugie musi wtedy przekonać mocniej.
  _Candidate? best;
  for (final channel in [
    if (EffortSignal.outputOf(recording) != null) ...[
      Channel.power,
      Channel.speed,
    ],
    Channel.heartRate,
  ]) {
    if (!recording.has(channel)) continue;
    final found = _bestOf(EffortSignal.from(channel, recording));
    if (found == null || found.score < _certain) continue;
    if (best == null || found.score > best.score) best = found;
  }
  return best?.ranges ?? const [];
}

/// Najmocniejszy ciągły wysiłek, np. tempo między rozgrzewką
/// a rozchodzeniem; `null`, gdy cały trening był równy albo zbyt zmienny.
TimeRange? findMainEffort(Recording recording) {
  _Candidate? best;
  var bestScore = 0.0;
  for (final signal in EffortSignal.combined(recording)) {
    for (final candidate in _candidatesFrom(signal)) {
      final score = candidate.scoreAsSingle;
      if (score > bestScore) (best, bestScore) = (candidate, score);
    }
  }
  return best?.refined.ranges.single;
}

/// Ocena, od której wystarcza sam jeden kanał.
const _certain = 0.3;

/// Najlepszy podział, który wygląda na interwały także po ustaleniu dokładnych
/// granic.
_Candidate? _bestOf(List<EffortSignal> signals) {
  final candidates = [
    for (final signal in signals)
      for (final candidate in _candidatesFrom(signal))
        if (candidate.areIntervals) candidate,
  ]..sort((a, b) => b.score.compareTo(a.score));
  for (final candidate in candidates) {
    final refined = candidate.refined;
    if (refined.areIntervals) return refined;
  }
  return null;
}

/// Wszystkie sposoby podziału sygnału na mocne i lżejsze odcinki.
Iterable<_Candidate> _candidatesFrom(EffortSignal signal) sync* {
  final sums = RunningSums(signal.values);
  // Samo tętno zmienia się powoli i krótszych odcinków nie pokaże.
  final shortest = signal.hasOutput ? 10 : 40;
  final segments = steadySegments(sums, shortest: signal.hasOutput ? 10 : 30);
  final levels = {for (final segment in segments) segment.level}.toList()
    ..sort();
  for (var index = 1; index < levels.length; index++) {
    final limit = (levels[index - 1] + levels[index]) / 2;
    final works = _worksAbove(limit, segments, shortest: shortest);
    if (works.isNotEmpty) yield _Candidate(signal, sums, works);
  }
}

typedef _Span = ({int from, int to});

/// Odcinki powyżej poziomu [limit]. Krótka przerwa w wysiłku zlewa się
/// z nim, a krótki zryw znika.
List<_Span> _worksAbove(
  double limit,
  List<SteadySegment> segments, {
  required int shortest,
}) {
  final runs = <({int from, int to, bool isWork})>[
    for (final (:from, :to, :level) in segments)
      (from: from, to: to, isWork: level > limit),
  ];
  final withoutGaps = _merged([
    for (final (index, run) in _merged(runs).indexed)
      (
        from: run.from,
        to: run.to,
        isWork:
            run.isWork ||
            index > 0 &&
                run.to < segments.last.to &&
                run.to - run.from < shortest,
      ),
  ]);
  return [
    for (final run in _merged([
      for (final run in withoutGaps)
        (
          from: run.from,
          to: run.to,
          isWork: run.isWork && run.to - run.from >= shortest,
        ),
    ]))
      if (run.isWork) (from: run.from, to: run.to),
  ];
}

/// Łączy sąsiednie fragmenty tego samego rodzaju.
List<({int from, int to, bool isWork})> _merged(
  List<({int from, int to, bool isWork})> runs,
) {
  final merged = <({int from, int to, bool isWork})>[];
  for (final run in runs) {
    if (merged.lastOrNull case final last? when last.isWork == run.isWork) {
      merged.last = (from: last.from, to: run.to, isWork: run.isWork);
    } else {
      merged.add(run);
    }
  }
  return merged;
}

/// Jeden możliwy podział na wysiłek i przerwy, razem z oceną.
class _Candidate {
  _Candidate(this._signal, this._sums, this._works);

  final EffortSignal _signal;
  final RunningSums _sums;
  final List<_Span> _works;

  int get _workTime => _works.fold(0, (sum, work) => sum + work.to - work.from);
  int get _restTime => _works.last.to - _works.first.from - _workTime;

  int get _longestRest => [
    for (var index = 1; index < _works.length; index++)
      _works[index].from - _works[index - 1].to,
  ].reduce(math.max);

  late final double _workLevel =
      _works.fold(0.0, (sum, work) => sum + _sums.sum(work.from, work.to)) /
      _workTime;

  late final double _restLevel =
      (_sums.sum(_works.first.from, _works.last.to) - _workLevel * _workTime) /
      _restTime;

  /// O ile różnią się od siebie poziomy odcinków wysiłku.
  late final double _levelSpread = math.sqrt(
    _works.fold(0.0, (sum, work) {
          final gap = _sums.mean(work.from, work.to) - _workLevel;
          return sum + gap * gap * (work.to - work.from);
        }) /
        _workTime,
  );

  /// Jak różne są długości odcinków: 0, gdy wszystkie są równe.
  late final double _lengthSpread = () {
    final average = _workTime / _works.length;
    final variance =
        _works.fold(0.0, (sum, work) {
          final gap = work.to - work.from - average;
          return sum + gap * gap;
        }) /
        _works.length;
    return math.sqrt(variance) / average;
  }();

  /// Im wyraźniejsza różnica, równiejsze odcinki i więcej wysiłku w całym
  /// zapisie, tym wyższa. Przy podobnych podziałach wygrywa drobniejszy, np.
  /// 24 × 30 s zamiast 3 serii.
  late final double score =
      math.max(0, _workLevel - _restLevel - _levelSpread) /
      (1 + _lengthSpread) *
      math.sqrt(_workTime / _sums.length) *
      (1 + 0.02 * math.min(_works.length, 12));

  /// Czy to naprawdę interwały, a nie przypadkowe zmiany tempa.
  bool get areIntervals {
    if (_works.length < 2 || _restTime == 0) return false;
    // Godzina jazdy, postój i następna godzina to jeszcze nie interwały.
    if (_workTime > _works.length * 30 * 60 || _longestRest > 15 * 60) {
      return false;
    }
    final difference = _workLevel - _restLevel;
    if (difference < 0.25 || _levelSpread > difference / 2) return false;
    final needed = 0.1 + 0.4 * _lengthSpread + (_works.length == 2 ? 0.1 : 0);
    if (score < needed) return false;
    final restShare = _restTime / (_restTime + _workTime);
    final areMany = _works.length > 2;
    return areMany && _lengthSpread <= 0.1 && restShare >= 0.03 ||
        _lengthSpread <= 0.25 && restShare >= (areMany ? 0.08 : 0.1) ||
        areMany && _lengthSpread <= 0.8 && restShare >= 0.15;
  }

  /// Jak wyraźnie jeden długi odcinek jest mocniejszy od reszty zapisu; 0,
  /// gdy ten podział tego nie pokazuje.
  double get scoreAsSingle {
    if (_works.length != 1) return 0;
    final outside = _sums.length - _workTime;
    if (_workTime < 8 * 60 || outside < 2 * 60) return 0;
    final rest =
        (_sums.sum(0, _sums.length) - _workLevel * _workTime) / outside;
    final difference = _workLevel - rest;
    if (difference < 0.4) return 0;
    // Odcinek, w którym jest też rozgrzewka, nie jest równy.
    final (:from, :to) = _works.single;
    var variance = 0.0;
    for (final value in _signal.values.getRange(from, to)) {
      variance += (value - _workLevel) * (value - _workLevel);
    }
    return math.max(0, difference - math.sqrt(variance / _workTime)) *
        math.sqrt(_workTime / _sums.length);
  }

  List<TimeRange> get ranges => [
    for (final (:from, :to) in _works)
      (from: Duration(seconds: from), to: Duration(seconds: to)),
  ];

  /// Ten sam podział z dokładniejszymi granicami.
  _Candidate get refined =>
      _Candidate(_signal, _sums, _signal.hasOutput ? _sharpened : _atTurns);

  /// Przesuwa każdą granicę w miejsce największego skoku w pobliżu.
  List<_Span> get _sharpened => _moved(90, margin: 5, (time, left, right) {
    final from = math.max(left, time - 60);
    final to = math.min(right, time + 60);
    final jump = _sums.mean(time, to) - _sums.mean(from, time);
    return jump * jump.abs() * (time - from) * (to - time) / (to - from);
  });

  /// Granice z samego tętna: wysiłek zaczyna się, gdy ostatni raz jest ono
  /// blisko najniższego przed odcinkiem, a kończy, gdy ostatni raz jest blisko
  /// najwyższego.
  List<_Span> get _atTurns {
    final beats = _signal.steadyBeats;
    double lowest(int from, int to) =>
        beats.getRange(from, to).reduce(math.min);
    double highest(int from, int to) =>
        beats.getRange(from, to).reduce(math.max);
    final spans = <_Span>[];
    for (final (index, work) in _works.indexed) {
      final before = spans.lastOrNull?.to ?? 0;
      final after = index + 1 < _works.length
          ? _works[index + 1].from
          : beats.length;
      final middle = (work.from + work.to) ~/ 2;
      final top = highest(middle, math.min(after, work.to + 60));
      final start = work.from <= 0
          ? 0
          : _lastWhere(
              math.max(before, work.from - 90),
              middle,
              fallback: work.from,
              (time, low) => beats[time] <= low + (top - low) * _near,
              lowest(math.max(before, work.from - 90), middle),
            );
      final end = work.to >= beats.length
          ? beats.length
          : _lastWhere(
              middle,
              after,
              fallback: work.to,
              (time, low) => beats[time] >= top - (top - low) * _nearTop,
              lowest(work.to, after),
            );
      spans.add((from: start, to: end));
    }
    return spans;
  }

  /// Jaka część różnicy między najniższym i najwyższym tętnem to jeszcze
  /// „blisko”. Po wysiłku serce zwalnia z opóźnieniem, więc na końcu
  /// wystarcza mniejszy spadek.
  static const _near = 0.12;
  static const _nearTop = 0.06;

  static int _lastWhere(
    int from,
    int to,
    bool Function(int time, double low) test,
    double low, {
    required int fallback,
  }) {
    for (var time = to - 1; time >= from; time--) {
      if (test(time, low)) return time;
    }
    return fallback;
  }

  List<int> get _edges => [
    for (final work in _works) ...[work.from, work.to],
  ];

  /// Dla każdej granicy wybiera sekundę, w której wysiłek najwyraźniej się
  /// zmienia, najwyżej o [reach] sekund dalej. [change] jest dodatnie, gdy
  /// wysiłek rośnie, a ujemne, gdy maleje.
  List<_Span> _moved(
    int reach,
    double Function(int time, int left, int right) change, {
    required int margin,
  }) {
    final edges = _edges;
    final moved = <int>[];
    for (final (index, edge) in edges.indexed) {
      // Zapis zaczyna się albo kończy w trakcie wysiłku.
      if (edge <= 0 || edge >= _sums.length) {
        moved.add(edge);
        continue;
      }
      final left = index == 0 ? 0 : moved[index - 1];
      final right = index + 1 < edges.length ? edges[index + 1] : _sums.length;
      var best = edge;
      var bestChange = double.negativeInfinity;
      for (
        var time = math.max(left + margin, edge - reach);
        time <= math.min(right - margin, edge + reach);
        time++
      ) {
        final value = change(time, left, right) * (index.isEven ? 1 : -1);
        if (value > bestChange) (best, bestChange) = (time, value);
      }
      moved.add(best);
    }
    return [
      for (var index = 0; index < moved.length; index += 2)
        (from: moved[index], to: moved[index + 1]),
    ];
  }
}
