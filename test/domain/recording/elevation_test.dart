import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/elevation.dart';
import 'package:planer_treningow/domain/recording/recording.dart';

import '../../recordings.dart';

/// Teren: kolejne odcinki jako sekundy, metry w górę i prędkość.
Recording _terrain(
  List<(int seconds, double climb, double speed)> parts, {
  Activity activity = Activity.running,
}) {
  var height = 100.0, meters = 0.0;
  final altitude = <double>[], distance = <double>[], speeds = <double>[];
  for (final (seconds, climb, speed) in parts) {
    for (var second = 0; second < seconds; second++) {
      altitude.add(height += climb / seconds);
      distance.add(meters += speed);
      speeds.add(speed);
    }
  }
  return Recording(
    activity: activity,
    start: DateTime.utc(2026, 12, 21, 17),
    channels: {
      Channel.altitude: altitude,
      Channel.distance: distance,
      Channel.speed: speeds,
    },
  );
}

/// Ten sam zapis z inną wysokością.
Recording _with(Recording recording, double Function(int, double) altitude) =>
    recording.withChannel(Channel.altitude, [
      for (final (second, value)
          in recording.valuesOf(Channel.altitude).indexed)
        altitude(second, value),
    ]);

void main() {
  final hills = _terrain(const [
    (300, 0, 3),
    (300, 30, 3),
    (300, 0, 3),
    (200, -12, 3),
    (300, 0, 3),
  ]);

  test('osobno sumuje podejścia i zejścia', () {
    final elevation = Elevation.of(hills)!;
    expect(elevation.total.up, closeTo(30, 0.5));
    expect(elevation.total.down, closeTo(12, 0.5));
    expect(elevation.lowest, closeTo(100, 0.5));
    expect(elevation.highest, closeTo(130, 0.5));
  });

  test('we fragmencie liczy tylko ten fragment', () {
    final elevation = Elevation.of(hills)!;
    expect(elevation.inRange(rangeOf(300, 450)).up, closeTo(15, 0.5));
    expect(elevation.inRange(rangeOf(300, 450)).down, 0);
    expect(elevation.inRange(rangeOf(0, 280)).up, 0);
  });

  test('wahania czujnika do 2 m nie są podejściem', () {
    final flat = _with(
      _terrain(const [(1200, 0, 3)]),
      (second, value) => value + 0.9 * math.sin(second / 20),
    );
    expect(Elevation.of(flat)!.total, (up: 0.0, down: 0.0));
  });

  test('zły pierwszy albo ostatni odczyt nie robi z płaskiego zbocza', () {
    // Tak zapisał początek jeden z prawdziwych zegarków: 87 m za wysoko.
    for (final wrongFrom in [1, 1196]) {
      final elevation = Elevation.of(
        _with(
          _terrain(const [(1200, 0, 3)]),
          (second, value) => second >= wrongFrom && second < wrongFrom + 4
              ? value + 87
              : value,
        ),
      )!;
      expect(elevation.total, (up: 0.0, down: 0.0));
      expect(elevation.steepestUp, closeTo(0, 0.001));
      expect(elevation.steepestDown, closeTo(0, 0.001));
    }
  });

  test('wysokość zmieniona na postoju i w pauzie nie jest podejściem', () {
    final standing = _terrain(const [(400, 0, 3), (120, 25, 0), (400, 0, 3)]);
    final elevation = Elevation.of(standing)!;
    expect(elevation.total.up, 0);
    // Bez tego wyszłoby 25%.
    expect(elevation.steepestUp, lessThan(0.03));
    expect(elevation.highest, closeTo(125, 0.5), reason: 'profil zostaje');

    final paused = Recording(
      activity: Activity.running,
      start: standing.start,
      channels: {
        for (final channel in [
          Channel.altitude,
          Channel.distance,
          Channel.speed,
        ])
          channel: [
            for (final (second, value) in standing.valuesOf(channel).indexed)
              second >= 400 && second < 520 ? Recording.missing : value,
          ],
      },
    );
    expect(Elevation.of(paused)!.total.up, 0);
    expect(Elevation.of(paused)!.steepestUp, closeTo(0, 0.01));
  });

  test('wspinaczka liczy się, chociaż do przodu prawie nie widać ruchu', () {
    // 500 m w górę na godzinę i 0,1 m/s w poziomie.
    final scramble = _terrain(const [
      (300, 0, 1.2),
      (720, 100, 0.1),
      (300, 0, 1.2),
    ], activity: Activity.hiking);
    expect(Elevation.of(scramble)!.total.up, closeTo(100, 1));
    // Winda i powolna zmiana pogody to nie wspinaczka.
    for (final (seconds, climb) in const [(60, 40.0), (3600, 40.0)]) {
      final standing = _terrain([
        (300, 0, 1.2),
        (seconds, climb, 0.05),
        (300, 0, 1.2),
      ], activity: Activity.hiking);
      expect(Elevation.of(standing)!.total.up, lessThan(6));
    }
  });

  test('nachylenie to metry w górę na metry drogi', () {
    final slope = Elevation.of(
      _terrain(const [(300, 0, 3), (200, 60, 3), (300, 0, 3)]),
    )!;
    expect(slope.steepestUp, closeTo(0.10, 0.005));
    expect(slope.steepestDown, closeTo(0, 0.005));
  });

  test('stromy szlak nie zatrzymuje się na 45%', () {
    // 60 m w górę i w dół na 100 m drogi.
    final ridge = Elevation.of(
      _terrain(const [
        (300, 0, 1),
        (400, 240, 1),
        (400, -240, 1),
        (300, 0, 1),
      ], activity: Activity.hiking),
    )!;
    expect(ridge.steepestUp, closeTo(0.6, 0.01));
    expect(ridge.steepestDown, closeTo(-0.6, 0.01));
  });

  group('tempo po płaskim', () {
    final climb = _terrain(const [(600, 180, 3)]);

    test('pod górę jest szybsze o koszt energii z pracy Minettiego', () {
      final flat = Elevation.of(climb)!.flatSpeedIn(rangeOf(100, 500))!;
      // Przy 10% metr kosztuje 5,97 J/kg zamiast 3,6.
      expect(flat, closeTo(3 * 5.968 / 3.6, 0.02));
    });

    test('ponad 45% nie zgaduje dalej', () {
      double flatOn(double meters) {
        final wall = _terrain([(600, meters, 1)]);
        return Elevation.of(wall)!.flatSpeedIn(rangeOf(100, 500))!;
      }

      expect(flatOn(420), closeTo(flatOn(270), 0.01));
    });

    test('na płaskim jest takie samo', () {
      final flat = _terrain(const [(600, 0, 3)]);
      expect(Elevation.of(flat)!.flatSpeedIn(flat.whole), closeTo(3, 0.001));
    });

    test('jest tylko w biegu', () {
      final ride = _terrain(const [(600, 180, 8)], activity: Activity.cycling);
      expect(Elevation.of(ride)!.flatSpeedIn(ride.whole), isNull);
    });
  });

  test('profil podaje wysokość co stały odcinek drogi', () {
    final elevation = Elevation.of(hills)!;
    final profile = elevation.profile(step: 100);
    expect(profile, hasLength(42), reason: '4,2 km');
    expect(profile[4], closeTo(100, 0.5));
    // Podejście zaczyna się po 900 m i ma 900 m.
    expect(profile[13], closeTo(113, 1));
    expect(profile[20], closeTo(130, 0.5));
    expect(
      elevation.metersAt(const Duration(seconds: 100)),
      closeTo(300, 0.01),
    );
  });

  test('nie ma wzniesień na maszynie ani bez drogi', () {
    final machine = _terrain(const [
      (600, 40, 3),
    ], activity: Activity.treadmill);
    expect(Elevation.of(machine), isNull);
    expect(
      Elevation.of(
        Recording(
          activity: Activity.running,
          start: hills.start,
          channels: {Channel.altitude: hills.valuesOf(Channel.altitude)},
        ),
      ),
      isNull,
    );
    expect(Elevation.of(_terrain(const [(20, 5, 3)])), isNull);
  });
}
