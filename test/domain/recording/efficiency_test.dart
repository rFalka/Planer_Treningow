import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/efficiency.dart';
import 'package:planer_treningow/domain/recording/elevation.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';

import '../../recordings.dart';

/// Praca i tętno w kolejnych odcinkach.
Recording _work(
  List<(int seconds, double output, double beats)> parts, {
  Channel channel = Channel.speed,
  Activity activity = Activity.running,
}) {
  List<double> spread(double Function((int, double, double)) valueOf) => [
    for (final part in parts)
      for (var second = 0; second < part.$1; second++) valueOf(part),
  ];
  return Recording(
    activity: activity,
    start: DateTime.utc(2026, 12, 21, 17),
    channels: {
      channel: spread((part) => part.$2),
      Channel.heartRate: spread((part) => part.$3),
    },
  );
}

Efficiency? _of(
  Recording recording, {
  WorkoutSplit? split,
  Elevation? elevation,
}) => Efficiency.of(
  recording,
  split ?? WorkoutSplit(const []),
  stepMeters: 0.2,
  elevation: elevation,
);

void main() {
  test('czujnik, który prawie cały czas pokazywał zero, nic nie mówi', () {
    // Marsz z rękami na poręczach: moc biegowa pojawia się tylko na chwilę.
    final walk = _work(
      const [(100, 180, 120), (1100, 0, 120)],
      channel: Channel.power,
      activity: Activity.treadmill,
    );
    expect(_of(walk), isNull);
    // W samych odcinkach wysiłku czujnik działał, więc zera w przerwach nie
    // przeszkadzają.
    final sprints = _work(
      const [(60, 400, 170), (240, 0, 120), (60, 400, 170), (240, 0, 120)],
      channel: Channel.power,
      activity: Activity.indoorCycling,
    );
    expect(
      _of(
        sprints,
        split: WorkoutSplit([rangeOf(0, 60), rangeOf(300, 360)]),
      )!.output,
      closeTo(400, 0.001),
    );
  });

  group('na uderzenie serca przypada', () {
    test('droga w biegu', () {
      final run = _of(_work(const [(1200, 3, 150)]))!;
      expect(run.channel, Channel.speed);
      expect(run.perBeat.value, closeTo(1.2, 0.001));
      expect(run.perBeat.label, '1,20 m');
    });

    test('energia przy pomiarze mocy', () {
      final ride = _of(
        _work(
          const [(1200, 200, 150)],
          channel: Channel.power,
          activity: Activity.cycling,
        ),
      )!;
      expect(ride.perBeat.value, closeTo(80, 0.001));
    });

    test('wysokość na schodach', () {
      final stairs = _of(
        _work(
          const [(1200, 90, 150)],
          channel: Channel.cadence,
          activity: Activity.stairs,
        ),
      )!;
      // 90 kroków po 20 cm na 150 uderzeń.
      expect(stairs.perBeat.value, closeTo(0.12, 0.001));
    });
  });

  group('w ciągłym wysiłku', () {
    test('porównuje połowy, licząc od 10. minuty', () {
      final run = _of(
        _work(const [(600, 3, 120), (1200, 3, 150), (1200, 3, 160)]),
      )!;
      final change = run.change!;
      expect(change.percent, closeTo(-6.25, 0.01));
      expect(change.extraBeats, closeTo(10, 0.01));
      expect(change.intervals, isNull);
    });

    test('wyższe tętno z szybszego biegu to nie zmęczenie', () {
      final run = _of(
        _work(const [(600, 3, 120), (1200, 3, 150), (1200, 3.2, 160)]),
      )!;
      expect(run.change!.percent, closeTo(0, 0.01));
      expect(run.change!.extraBeats, closeTo(0, 0.01));
    });

    test('krótszym niż 20 min nie ma czego porównywać', () {
      expect(_of(_work(const [(1000, 3, 150)]))!.change, isNull);
    });
  });

  group('w interwałach', () {
    List<(int, double, double)> laps(List<(double, double)> efforts) => [
      for (final (output, beats) in efforts) ...[
        (240, output, beats),
        (180, 1.5, 120),
      ],
    ];
    WorkoutSplit splitOf(int count) => WorkoutSplit([
      for (var index = 0; index < count; index++)
        rangeOf(index * 420, index * 420 + 240),
    ]);

    test('porównuje drugi z ostatnim, bo pierwszy zaczyna z niższego', () {
      final run = _of(
        _work(laps(const [(4, 150), (4, 160), (4, 165), (3.8, 168)])),
        split: splitOf(4),
      )!;
      final change = run.change!;
      expect(change.intervals, 4);
      expect(change.percent, closeTo((3.8 / 168 / (4 / 160) - 1) * 100, 0.01));
      expect(change.extraBeats, closeTo(16, 0.01));
    });

    test('dwa albo różnej długości nie dają porównania', () {
      expect(
        _of(_work(laps(const [(4, 150), (4, 160)])), split: splitOf(2))!.change,
        isNull,
      );
      final mixed = WorkoutSplit([
        rangeOf(0, 240),
        rangeOf(420, 660),
        rangeOf(840, 900),
      ]);
      expect(
        _of(
          _work(laps(const [(4, 150), (4, 160), (4, 165)])),
          split: mixed,
        )!.change,
        isNull,
      );
    });

    test('punkt to jeden interwał z tętnem z drugiej połowy', () {
      final recording = _work([
        for (final (speed, beats) in const [
          (3.6, 150.0),
          (4.0, 160.0),
          (4.4, 172.0),
        ]) ...[(120, speed, 130), (120, speed, beats), (180, 1.5, 120)],
      ]);
      final run = _of(recording, split: splitOf(3))!;
      expect(
        [for (final point in run.points) (point.order, point.beats.round())],
        [(0, 150), (1, 160), (2, 172)],
      );
      expect(run.isVaried, isTrue);
    });
  });

  group('wykres punktów', () {
    test('ma sens dopiero, gdy praca się zmieniała', () {
      expect(_of(_work(const [(1800, 3, 150)]))!.isVaried, isFalse);
      expect(
        _of(_work(const [(900, 3, 150), (900, 3.6, 165)]))!.isVaried,
        isTrue,
      );
    });

    test('na schodach bez interwałów byłyby to błędy zegarka', () {
      final stairs = _work(
        const [(900, 80, 150), (900, 100, 165)],
        channel: Channel.cadence,
        activity: Activity.stairs,
      );
      expect(_of(stairs)!.isVaried, isFalse);
    });

    test('przy długim treningu punktów jest najwyżej 60', () {
      final long = _of(_work(const [(4 * 3600, 3, 140)]))!;
      expect(long.points.length, inInclusiveRange(50, 60));
      expect(long.points.first.order, 0);
      expect(long.points.last.order, 1);
    });
  });

  test('podejście pod górę nie wygląda na spadek wydajności', () {
    // Druga połowa pod górę 10%, wolniej, ale z tym samym kosztem.
    const costly = 5.968 / 3.6;
    var height = 100.0, meters = 0.0;
    final speeds = [
      for (var second = 0; second < 3000; second++)
        second < 1800 ? 3.0 : 3.0 / costly,
    ];
    final recording = Recording(
      activity: Activity.running,
      start: DateTime.utc(2026, 12, 21, 17),
      channels: {
        Channel.speed: speeds,
        Channel.distance: [for (final speed in speeds) meters += speed],
        Channel.altitude: [
          for (final (second, speed) in speeds.indexed)
            height += second < 1800 ? 0 : speed * 0.1,
        ],
        Channel.heartRate: List.filled(3000, 150),
      },
    );
    final plain = _of(recording)!;
    expect(plain.isFlattened, isFalse);
    expect(plain.change, isNull, reason: 'prędkość spadła o 40%');
    final flat = _of(recording, elevation: Elevation.of(recording))!;
    expect(flat.isFlattened, isTrue);
    expect(flat.change!.percent, closeTo(0, 1));
  });

  test('zmiany nie ma, gdy połowy różnią się samą pracą', () {
    EfficiencyChange? changeAt(double speed) =>
        _of(_work([(1800, 3, 150), (1200, speed, 150)]))!.change;
    expect(changeAt(2.6)!.percent, closeTo(-13.3, 0.2));
    // Przy dużo wolniejszym biegu liczba mówiłaby tylko o tempie.
    expect(changeAt(2.4), isNull);
    expect(changeAt(3.6), isNull);
  });

  test('w górach i na nartach sama prędkość nic nie mówi', () {
    for (final activity in [Activity.hiking, Activity.skiing]) {
      expect(_of(recordingOf(const [(1800, 0.5)], activity: activity)), isNull);
    }
  });

  test('bez tętna albo bez pracy nie ma wydajności', () {
    expect(
      _of(recordingOf(const [(1200, 0.5)], channels: const {Channel.speed})),
      isNull,
    );
    expect(
      _of(
        recordingOf(const [(1200, 0.5)], channels: const {Channel.heartRate}),
      ),
      isNull,
    );
  });
}
