import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/best_efforts.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';

/// Zapis z prędkością i mocą w kolejnych odcinkach.
Recording _ride(
  List<(int seconds, double speed, double watts)> parts, {
  Activity activity = Activity.cycling,
}) {
  var meters = 0.0;
  final speeds = [
    for (final (seconds, speed, _) in parts)
      for (var second = 0; second < seconds; second++) speed,
  ];
  return Recording(
    activity: activity,
    start: DateTime.utc(2026, 12, 21, 17),
    channels: {
      Channel.speed: speeds,
      // Pauza nie ma pomiarów.
      Channel.distance: [
        for (final speed in speeds) meters += speed.isNaN ? 0 : speed,
      ],
      Channel.power: [
        for (final (seconds, _, watts) in parts)
          for (var second = 0; second < seconds; second++) watts,
      ],
    },
  );
}

void main() {
  final ride = _ride(const [
    (600, 8, 180),
    (60, 12, 400),
    (300, 8, 180),
    (300, 10, 300),
    (600, 8, 180),
  ]);

  test('najwyższa średnia trafia w swój odcinek', () {
    final best = BestEfforts(ride);
    final minute = best.highest(Channel.power, const Duration(minutes: 1))!;
    expect(minute.value, 400);
    expect(minute.range.from, const Duration(minutes: 10));
    expect(minute.range.to, const Duration(minutes: 11));
    final five = best.highest(Channel.power, const Duration(minutes: 5))!;
    expect(five.value, 300);
    expect(five.range.from, const Duration(minutes: 16));
  });

  test('pauza obniża średnią, więc nie da się jej ominąć', () {
    const none = double.nan;
    final paused = BestEfforts(
      _ride(const [(60, 10, 300), (60, none, none), (60, 10, 300)]),
    );
    final best = paused.highest(Channel.power, const Duration(minutes: 2))!;
    expect(best.value, 150);
  });

  group('przerwa w pomiarze tętna', () {
    const none = double.nan;

    /// 10 min przy 150, przerwa i 10 min przy 160.
    Recording workout(int gap, {bool hasSpeed = false}) => Recording(
      activity: Activity.cycling,
      start: DateTime.utc(2026, 12, 21, 17),
      channels: {
        Channel.heartRate: [
          ...List.filled(600, 150),
          ...List.filled(gap, none),
          ...List.filled(600, 160),
        ],
        if (hasSpeed) Channel.speed: List.filled(1200 + gap, 8),
      },
    );
    BestAverage? twentyIn(Recording recording) =>
        BestEfforts(recording)
            .highest(Channel.heartRate, const Duration(minutes: 20));

    test('to nie zero uderzeń', () {
      final short = twentyIn(workout(30))!;
      // 570 s przy 150 i 600 s przy 160.
      expect(short.value, closeTo((570 * 150 + 600 * 160) / 1170, 0.01));
      expect(short.range.from, const Duration(seconds: 30));
      // Z długą nie wiadomo, jakie tętno było przez cały ten czas.
      expect(twentyIn(workout(300)), isNull);
      expect(
        BestEfforts(workout(300))
            .highest(Channel.heartRate, const Duration(minutes: 10))!
            .value,
        160,
      );
    });

    test('bez żadnego wyniku nie ma wiersza', () {
      expect(BestEfforts(workout(900)).times.last, const Duration(minutes: 10));
      expect(
        BestEfforts(workout(900, hasSpeed: true)).times.last,
        const Duration(minutes: 30),
      );
    });
  });

  test('czasy są krótsze niż zapis, a kilkanaście sekund tylko przy mocy', () {
    expect(BestEfforts(ride).times.first, const Duration(seconds: 15));
    expect(BestEfforts(ride).times.last, const Duration(minutes: 30));
    final run = Recording(
      activity: Activity.running,
      start: ride.start,
      channels: {Channel.speed: List.filled(400, 3)},
    );
    expect(BestEfforts(run).times, const [
      Duration(minutes: 1),
      Duration(minutes: 2),
      Duration(minutes: 5),
    ]);
  });

  test('kadencja jest wynikiem tylko na schodach', () {
    Recording steps(Activity activity) => Recording(
      activity: activity,
      start: ride.start,
      channels: {
        Channel.cadence: List.filled(400, 90),
        Channel.heartRate: List.filled(400, 150),
      },
    );
    expect(BestEfforts(steps(Activity.stairs)).channels, const [
      Channel.cadence,
      Channel.heartRate,
    ]);
    expect(BestEfforts(steps(Activity.running)).channels, const [
      Channel.heartRate,
    ]);
  });

  group('najszybsze odcinki', () {
    test('mają czas co do ułamka sekundy', () {
      final run = _ride(const [
        (300, 3, 0),
        (300, 4.3, 0),
        (300, 3, 0),
      ], activity: Activity.running);
      final kilometre = BestEfforts(run).distances
          .firstWhere((best) => best.meters == 1000);
      expect(kilometre.seconds, closeTo(1000 / 4.3, 0.01));
      expect(kilometre.range.from.inSeconds, closeTo(300, 1));
    });

    test('są tylko te, które mieszczą się w treningu', () {
      final run = _ride(const [(1200, 3, 0)], activity: Activity.running);
      expect(
        [for (final best in BestEfforts(run).distances) best.meters],
        [400, 1000, 3000],
      );
    });

    test('bez dystansu ich nie ma', () {
      final power = Recording(
        activity: Activity.cycling,
        start: ride.start,
        channels: {Channel.power: List.filled(600, 200)},
      );
      expect(BestEfforts(power).distances, isEmpty);
    });
  });
}
