import 'dart:math' as math;

import '../time_range.dart';
import 'channel.dart';
import 'elevation.dart';
import 'recording.dart';

/// Co się działo na trasie w danej chwili.
enum TerrainKind { climb, descent, flat, stop }

/// Podejście albo zejście w jednym kawałku.
class Slope {
  Slope._(this.range, this._terrain)
    : moving = _terrain._movingIn(range),
      meters = _terrain._elevation.inRange(range);

  final TimeRange range;
  final Terrain _terrain;

  /// Czas ruchu, bez postojów w środku.
  final Duration moving;

  /// Ile metrów w górę i w dół.
  final ({double up, double down}) meters;

  double get up => meters.up;

  /// Średnie nachylenie, np. 0,18 to 18% pod górę.
  double get grade {
    final distance = _terrain._recording.metersIn(range);
    return distance == null || distance == 0
        ? 0
        : (meters.up - meters.down) / distance;
  }

  /// Metry w górę na godzinę ruchu.
  double get climbPerHour => meters.up / (moving.inSeconds / 3600);

  /// Średnie tętno w ruchu; `null` bez pomiaru.
  late final double? beats = _terrain._movingBeatsIn(range);

  /// Metry w górę na 100 uderzeń serca; `null` bez pomiaru tętna.
  double? get perHundredBeats => switch (beats) {
    final beats? => meters.up / (beats * moving.inSeconds / 60) * 100,
    null => null,
  };
}

/// Trasa w terenie rozłożona na podejścia, zejścia, płaskie odcinki
/// i postoje.
///
/// Na wędrówce tempo samo nic nie mówi, bo decyduje teren. Dopiero osobno
/// widać, jak szybko i przy jakim tętnie szło się pod górę.
class Terrain {
  Terrain._(this._recording, this._elevation);

  /// `null`, gdy trasa jest za płaska albo nie ma pomiaru wysokości.
  static Terrain? of(Recording recording, Elevation? elevation) =>
      elevation == null ||
          math.max(elevation.total.up, elevation.total.down) < _leastMeters
      ? null
      : Terrain._(recording, elevation);

  /// Na płaskiej trasie podział nie ma sensu.
  static const _leastMeters = 100;

  final Recording _recording;
  final Elevation _elevation;

  /// Od takiego nachylenia odcinek jest podejściem albo zejściem.
  static const _steep = 0.05;

  late final List<TerrainKind> _kinds = [
    for (final (second, grade) in _elevation.grades.indexed)
      _elevation.isStanding(second)
          ? TerrainKind.stop
          : grade >= _steep
          ? TerrainKind.climb
          : grade <= -_steep
          ? TerrainKind.descent
          : TerrainKind.flat,
  ];

  /// Ile czasu zajęła część [kind]; pauza zegarka to postój.
  Duration timeIn(TerrainKind kind) =>
      Duration(seconds: _kinds.where((other) => other == kind).length);

  /// Czas w ruchu, bez postojów i pauz.
  Duration get moving => _recording.length - timeIn(TerrainKind.stop);

  /// Średnie tętno w części [kind]; `null` bez pomiaru.
  double? beatsIn(TerrainKind kind) =>
      _averageBeats(0, _kinds.length, (second) => _kinds[second] == kind);

  /// O ile metrów zmieniła się wysokość w części [kind]; w dół ujemnie.
  double metersIn(TerrainKind kind) => _kinds.indexed
      .where((entry) => entry.$2 == kind)
      .fold(0, (sum, entry) => sum + _elevation.climbedAt(entry.$1));

  Duration _movingIn(TimeRange range) => Duration(
    seconds: _kinds
        .sublist(
          range.from.inSeconds,
          math.min(range.to.inSeconds, _kinds.length),
        )
        .where((kind) => kind != TerrainKind.stop)
        .length,
  );

  double? _movingBeatsIn(TimeRange range) => _averageBeats(
    range.from.inSeconds,
    math.min(range.to.inSeconds, _kinds.length),
    (second) => _kinds[second] != TerrainKind.stop,
  );

  double? _averageBeats(int from, int to, bool Function(int second) counts) {
    final beats = _recording.valuesOf(Channel.heartRate);
    if (beats.isEmpty) return null;
    var sum = 0.0, count = 0;
    for (var second = from; second < to; second++) {
      if (beats[second].isNaN || !counts(second)) continue;
      sum += beats[second];
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  /// Dłuższe podejścia po kolei.
  late final List<Slope> climbs = [
    for (final range in _rangesOf(TerrainKind.climb))
      if (Slope._(range, this) case final slope
          when slope.up >= _leastClimb && slope.moving >= _shortestClimb)
        slope,
  ];

  /// Pierwsze i ostatnie z podobnie stromych podejść od 100 m; `null`, gdy
  /// takich nie ma.
  ///
  /// `change` to zmiana metrów w górę na uderzenie serca, np. −0,14. Metr
  /// w górę kosztuje najmniej na stromym, więc porównanie różnych nachyleń
  /// mówiłoby głównie o terenie.
  late final ({Slope first, Slope last, double change})? similarClimbs = () {
    final long = [
      for (final climb in climbs)
        if (climb.up >= 100 && climb.beats != null) climb,
    ];
    if (long.length < 2) return null;
    final last = long.last;
    for (final first in long.take(long.length - 1)) {
      final ratio = first.grade / last.grade;
      if (ratio < _similar && ratio > 1 / _similar) {
        return (
          first: first,
          last: last,
          change: last.perHundredBeats! / first.perHundredBeats! - 1,
        );
      }
    }
    return null;
  }();

  static const _similar = 1.35;

  /// Krótsze podejście niczego nie mówi o tętnie, bo serce nie zdąży za nim.
  static const _leastClimb = 40;
  static const _shortestClimb = Duration(minutes: 4);

  /// Przerwa w podejściu, która go jeszcze nie kończy: postój, wypłaszczenie
  /// albo krótkie zejście.
  static const _longestBreak = 300;
  static const _mostLost = 15.0;

  /// Ciągłe odcinki [kind] z pominięciem krótkich przerw.
  List<TimeRange> _rangesOf(TerrainKind kind) {
    final ranges = <({int from, int to})>[];
    int? from;
    for (var second = 0; second <= _kinds.length; second++) {
      if (second < _kinds.length && _kinds[second] == kind) {
        from ??= second;
      } else if (from case final start?) {
        ranges.add((from: start, to: second));
        from = null;
      }
    }
    final joined = <({int from, int to})>[];
    for (final range in ranges) {
      if (joined.lastOrNull case final last?
          when _isShort(last.to, range.from)) {
        joined.last = (from: last.from, to: range.to);
      } else {
        joined.add(range);
      }
    }
    return [
      for (final (:from, :to) in joined)
        (from: Duration(seconds: from), to: Duration(seconds: to)),
    ];
  }

  bool _isShort(int from, int to) {
    final moving = _kinds
        .sublist(from, to)
        .where((kind) => kind != TerrainKind.stop)
        .length;
    return moving <= _longestBreak &&
        _elevation.inRange((
              from: Duration(seconds: from),
              to: Duration(seconds: to),
            )).down <
            _mostLost;
  }
}
