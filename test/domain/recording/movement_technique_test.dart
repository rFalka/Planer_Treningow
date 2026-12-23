import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/movement_technique.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';

import '../../recordings.dart';

/// Bieg, w którym kadencja spada, a kontakt z podłożem się wydłuża.
Recording _tiring({Activity activity = Activity.running}) => Recording(
  activity: activity,
  start: DateTime.utc(2026, 12, 21, 17),
  channels: {
    Channel.speed: List.filled(400, 3.4),
    Channel.cadence: [
      for (var second = 0; second < 400; second++) second < 200 ? 180 : 170,
    ],
    Channel.contactTime: [
      for (var second = 0; second < 400; second++) second < 200 ? 220 : 240,
    ],
  },
);

void main() {
  test('porównuje początek ciągłego biegu z końcem', () {
    final technique = MovementTechnique.of(_tiring(), WorkoutSplit(const []))!;
    expect(technique.isAcrossIntervals, isFalse);
    final cadence = technique.traits.first;
    expect(cadence.channel, Channel.cadence);
    expect((cadence.start, cadence.average, cadence.end), (180, 175, 170));
  });

  test('w interwałach porównuje pierwszy z ostatnim', () {
    final technique = MovementTechnique.of(
      _tiring(),
      WorkoutSplit([rangeOf(50, 100), rangeOf(180, 220), rangeOf(300, 350)]),
    )!;
    expect(technique.isAcrossIntervals, isTrue);
    final contact = technique.traits.firstWhere(
      (trait) => trait.channel == Channel.contactTime,
    );
    expect((contact.start, contact.end), (220, 240));
  });

  test('długość kroku wychodzi z prędkości i kadencji', () {
    final technique = MovementTechnique.of(_tiring(), WorkoutSplit(const []))!;
    final step = technique.traits.firstWhere(
      (trait) => trait.channel == Channel.stepLength,
    );
    // 3,4 m/s przy 180 krokach na minutę to 1,13 m na krok.
    expect(step.start, closeTo(1.133, 0.001));
    expect(step.end, closeTo(1.2, 0.001));
  });

  test('na rowerze i na schodach nie ma techniki biegu', () {
    for (final activity in [Activity.cycling, Activity.stairs]) {
      expect(
        MovementTechnique.of(
          _tiring(activity: activity),
          WorkoutSplit(const []),
        ),
        isNull,
      );
    }
  });
}
