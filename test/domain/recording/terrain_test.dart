import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/elevation.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/terrain.dart';

import '../../recordings.dart';

Terrain? _terrainOf(Recording recording) =>
    Terrain.of(recording, Elevation.of(recording));

void main() {
  /// Dojście, podejście 20%, postój, pauza, zejście i powrót po płaskim.
  final hike = hikeOf(const [
    (900, 0, 1.2, 110),
    (1800, 180, 0.5, 150),
    (600, 0, 0, 120),
    (900, 0, 0, null),
    (1500, -180, 0.8, 125),
    (600, 0, 1.2, 105),
  ]);

  group('części trasy', () {
    final terrain = _terrainOf(hike)!;

    test('mają swój czas, a pauza to postój', () {
      int minutes(TerrainKind kind) => terrain.timeIn(kind).inMinutes;
      expect(minutes(TerrainKind.climb), closeTo(30, 2));
      expect(minutes(TerrainKind.descent), closeTo(25, 2));
      expect(minutes(TerrainKind.flat), closeTo(25, 3));
      expect(minutes(TerrainKind.stop), closeTo(25, 1));
      expect(terrain.moving.inMinutes, closeTo(80, 1));
    });

    test('mają własne tętno i metry', () {
      expect(terrain.beatsIn(TerrainKind.climb), closeTo(150, 2));
      expect(terrain.beatsIn(TerrainKind.descent), closeTo(125, 2));
      expect(terrain.beatsIn(TerrainKind.stop), closeTo(120, 2));
      expect(terrain.metersIn(TerrainKind.climb), closeTo(180, 6));
      expect(terrain.metersIn(TerrainKind.descent), closeTo(-180, 6));
      expect(terrain.metersIn(TerrainKind.stop), closeTo(0, 1));
    });
  });

  test('podejście ma nachylenie i tempo w pionie', () {
    final climb = _terrainOf(hike)!.climbs.single;
    expect(climb.up, closeTo(180, 5));
    // 180 m w górę na 900 m drogi.
    expect(climb.grade, closeTo(0.2, 0.02));
    // 180 m w pół godziny.
    expect(climb.climbPerHour, closeTo(360, 15));
    expect(climb.beats, closeTo(150, 1));
    // 30 min po 150 uderzeń to 4500 uderzeń na 180 m.
    expect(climb.perHundredBeats, closeTo(4, 0.2));
  });

  test('krótki postój i wypłaszczenie nie dzielą podejścia', () {
    final joined = _terrainOf(
      hikeOf(const [
        (900, 120, 0.7, 145),
        (400, 0, 0, 115),
        (120, 0, 1, 120),
        (900, 120, 0.7, 147),
        (300, 0, 1, 110),
      ]),
    )!;
    expect(joined.climbs.single.up, closeTo(240, 6));
    // Postój nie liczy się do czasu ruchu ani do tętna.
    expect(joined.climbs.single.moving.inMinutes, closeTo(32, 1));
    expect(joined.climbs.single.beats, closeTo(144.4, 1));
  });

  test('zejście i dłuższy płaski odcinek kończą podejście', () {
    for (final between in const [
      (200, -30.0, 0.9, 115.0),
      (600, 0.0, 1.0, 115.0),
    ]) {
      final terrain = _terrainOf(
        hikeOf([(900, 120, 0.7, 145), between, (900, 120, 0.7, 147)]),
      )!;
      expect(terrain.climbs, hasLength(2), reason: '$between');
    }
  });

  test('za krótkie i za niskie wzniesienia to jeszcze nie podejścia', () {
    final terrain = _terrainOf(
      hikeOf(const [
        (1500, 150, 0.5, 150),
        (600, 0, 1, 110),
        // 50 m w 2 min i 30 m w prawie 7 min.
        (120, 50, 0.9, 160),
        (600, 0, 1, 110),
        (400, 30, 1.1, 130),
        (600, 0, 1, 110),
      ]),
    )!;
    expect(terrain.climbs, hasLength(1));
    expect(terrain.climbs.single.up, closeTo(150, 5));
  });

  test('płaska trasa nie ma czego dzielić', () {
    expect(_terrainOf(hikeOf(const [(3600, 30, 1.3, 115)])), isNull);
    expect(
      _terrainOf(
        recordingOf(const [(1800, 0.7)], activity: Activity.treadmill),
      ),
      isNull,
    );
  });

  group('podobne podejścia', () {
    /// Dwa podejścia po 150 m; drugie trwa [seconds] przy tętnie [beats].
    Terrain day({int seconds = 1500, double beats = 150, double speed = 0.5}) =>
        _terrainOf(
          hikeOf([
            (1500, 150, 0.5, 150),
            (1500, -150, 0.8, 120),
            (seconds, 150, speed, beats),
            (300, 0, 1, 110),
          ]),
        )!;

    test('pokazują, o ile mniej metrów przypada na uderzenie', () {
      // Ta sama droga i wysokość, ale o jedną czwartą dłużej i przy wyższym
      // tętnie.
      final (:first, :last, :change) = day(
        seconds: 1875,
        speed: 0.4,
        beats: 156,
      ).similarClimbs!;
      expect(first.range.from, lessThan(last.range.from));
      expect(change, closeTo(1 / (1.25 * 1.04) - 1, 0.03));
    });

    test('takie same nie różnią się niczym', () {
      expect(day().similarClimbs!.change, closeTo(0, 0.03));
    });

    test('krótkich się nie porównuje', () {
      final terrain = _terrainOf(
        hikeOf(const [
          (600, 60, 0.5, 150),
          (900, 0, 1, 115),
          (600, 60, 0.5, 158),
          (300, 0, 1, 110),
        ]),
      )!;
      expect(terrain.climbs, hasLength(2));
      expect(terrain.similarClimbs, isNull);
    });

    test('dużo łagodniejszego nie porównuje się ze stromym', () {
      expect(day(seconds: 1500, speed: 1.2).similarClimbs, isNull);
    });
  });
}
