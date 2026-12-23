import 'dart:math' as math;

import 'channel.dart';
import 'recording.dart';

typedef _Span = ({int from, int to});

/// Nagłe skoki tętna, których serce nie robi: pas się przesunął albo zegarek
/// na chwilę zgubił puls.
class HeartRateSpikes {
  HeartRateSpikes._(this._recording, this._spans);

  /// `null`, gdy w zapisie nie ma skoków.
  static HeartRateSpikes? of(Recording recording) {
    final beats = recording.valuesOf(Channel.heartRate);
    final spans = <_Span>[];
    var from = 0;
    // Po pauzie tętno ma prawo być inne, więc każdy fragment między pauzami
    // sprawdza się osobno.
    for (var second = 0; second <= beats.length; second++) {
      if (second < beats.length && !beats[second].isNaN) continue;
      _findIn(beats, from, second, spans);
      from = second + 1;
    }
    return spans.isEmpty ? null : HeartRateSpikes._(recording, spans);
  }

  static void _findIn(List<double> beats, int from, int to, List<_Span> spans) {
    /// Różnica między tętnem a środkową wartością z tyle samo sekund przed
    /// i po, najwyżej z pół minuty.
    double gapAt(int second) {
      final reach = math.min(_reach, math.min(second - from, to - 1 - second));
      final near = beats.sublist(second - reach, second + reach + 1)..sort();
      return (beats[second] - near[reach]).abs();
    }

    for (var second = from; second < to; second++) {
      if (gapAt(second) <= _jump) continue;
      // Skok razem z drogą do niego i z powrotem.
      var (first, last) = (second, second);
      while (first > from && gapAt(first - 1) > _back) {
        first--;
      }
      while (last < to - 1 && gapAt(last + 1) > _back) {
        last++;
      }
      if (_isAbrupt(beats, first, last + 1)) {
        spans.add((from: first, to: last + 1));
      }
      second = last;
    }
  }

  /// Czy tętno naprawdę skoczyło, a nie szybko opadło i wróciło, jak na
  /// zjeździe. Serce nie zmienia tempa o 10 uderzeń w 2 s.
  static bool _isAbrupt(List<double> beats, int from, int to) {
    for (
      var second = math.max(2, from);
      second < math.min(to + 2, beats.length);
      second++
    ) {
      if ((beats[second] - beats[second - 2]).abs() >= 10) return true;
    }
    return false;
  }

  final Recording _recording;
  final List<_Span> _spans;

  /// Z tylu sekund po każdej stronie bierze się wartość środkową.
  static const _reach = 15;

  /// Różnica, od której to już skok, i ta, przy której skok się kończy.
  static const _jump = 15;
  static const _back = 5;

  int get count => _spans.length;

  Duration get time => Duration(
    seconds: _spans.fold(0, (sum, span) => sum + span.to - span.from),
  );

  /// Zapis, w którym skoki zastąpiła prosta między sąsiednimi pomiarami.
  late final Recording removed = () {
    final beats = [..._recording.valuesOf(Channel.heartRate)];
    for (final (:from, :to) in _spans) {
      final before = from > 0 ? beats[from - 1] : Recording.missing;
      final after = to < beats.length ? beats[to] : Recording.missing;
      final start = before.isNaN ? after : before;
      final end = after.isNaN ? before : after;
      for (var second = from; second < to; second++) {
        beats[second] =
            start + (end - start) * (second - from + 1) / (to - from + 1);
      }
    }
    return _recording.withChannel(Channel.heartRate, beats);
  }();
}
