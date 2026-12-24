import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/aerobic_capacity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';

import '../../recordings.dart';

/// Schody z kolejnych odcinków: sekundy, kroki na minutę i tętno.
Recording _stairs(
  List<(int seconds, double steps, double beats)> parts, {
  Activity activity = Activity.stairs,
}) => Recording(
  activity: activity,
  start: DateTime.utc(2026, 12, 21, 17),
  channels: {
    Channel.cadence: [
      for (final (seconds, steps, _) in parts) ...List.filled(seconds, steps),
    ],
    Channel.heartRate: [
      for (final (seconds, _, beats) in parts) ...List.filled(seconds, beats),
    ],
  },
);

AerobicCapacity? _of(
  Recording recording,
  List<(int, int)> work, {
  HeartRateZones? zones,
}) => AerobicCapacity.of(
  recording,
  WorkoutSplit([for (final (from, to) in work) rangeOf(from, to)]),
  zones: zones ?? HeartRateZones.fromMax(200),
  stepMeters: 0.2,
);

void main() {
  test('przy tętnie maksymalnym to po prostu koszt pracy', () {
    // 100 kroków po 20 cm to 20 m na minutę: 3,5 + 2 × 20.
    final all = _of(_stairs(const [(300, 100, 200)]), const [(0, 300)])!;
    expect(all.estimate, closeTo(43.5, 0.01));
    expect(all.climb, closeTo(20, 0.01));
    expect(all.beatsShare, closeTo(1, 0.001));
    expect(all.low, closeTo(43.5 * 0.8, 0.01));
    expect(all.high, closeTo(43.5 * 1.2, 0.01));
  });

  test('przy niższym koszt dzieli się przez zajętą część zakresu', () {
    // 172 to 80% drogi od 60 do 200.
    final most = _of(_stairs(const [(300, 100, 172)]), const [(0, 300)])!;
    expect(most.estimate, closeTo(3.5 + 40 / 0.8, 0.01));
  });

  test('z interwałów bierze średnią, każdy z ostatniej minuty', () {
    final intervals = _of(
      _stairs(const [
        (180, 100, 150),
        (60, 100, 186),
        (180, 60, 130),
        (180, 110, 160),
        (60, 110, 193),
      ]),
      const [(0, 240), (420, 660)],
    )!;
    expect(intervals.efforts, hasLength(2));
    expect(intervals.efforts.first.beats, closeTo(186, 0.01));
    expect(
      intervals.estimate,
      closeTo(((3.5 + 40 / (126 / 140)) + (3.5 + 44 / (133 / 140))) / 2, 0.01),
    );
  });

  test('w długim wysiłku liczy się pierwsze 10 minut', () {
    // Potem tętno rośnie dalej, choć praca jest ta sama.
    final long = _of(_stairs(const [(600, 80, 170), (1800, 80, 190)]), const [
      (0, 2400),
    ])!;
    expect(long.efforts.single.beats, closeTo(170, 0.01));
  });

  test('bez podziału bierze cały zapis', () {
    expect(_of(_stairs(const [(1200, 90, 180)]), const []), isNotNull);
  });

  test('za krótki albo za lekki wysiłek nic nie mówi', () {
    expect(_of(_stairs(const [(150, 100, 190)]), const [(0, 150)]), isNull);
    expect(_of(_stairs(const [(600, 60, 150)]), const [(0, 600)]), isNull);
  });

  test('nie ma go poza schodami i bez tętna maksymalnego', () {
    const work = [(0, 600)];
    final run = _stairs(const [(600, 170, 180)], activity: Activity.running);
    expect(_of(run, work), isNull);
    expect(
      AerobicCapacity.of(
        _stairs(const [(600, 100, 180)]),
        WorkoutSplit([rangeOf(0, 600)]),
        zones: null,
        stepMeters: 0.2,
      ),
      isNull,
    );
  });

  test('tętno ponad maksymalnym ze stref nie obniża wyniku', () {
    final over = _of(_stairs(const [(300, 100, 206)]), const [(0, 300)])!;
    expect(over.estimate, closeTo(43.5, 0.01));
  });
}
