import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/session_json.dart';
import 'package:planer_treningow/domain/assigned_workout.dart';
import 'package:planer_treningow/domain/comeback.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';
import 'package:planer_treningow/domain/workout_variant.dart';

final _workout = Workout(
  name: 'Upper',
  warmUp: [TimedExercise(name: 'Plank', duration: const Duration(seconds: 30))],
  mainExercises: [
    StrengthExercise(
      name: 'Bench',
      reps: IntRange(6, 8),
      sets: 3,
      tracksWeight: true,
      rampUp: RampUp.parse('10 bar, 6 @ 60%, 3 @ 80%', barKg: 20),
    ),
    StrengthExercise(name: 'Dip', reps: IntRange.exactly(8), sets: 2),
  ],
);

/// Zapis i odczyt przez prawdziwy tekst JSON, tak jak na dysku.
SavedSession _roundTrip(SavedSession saved) =>
    sessionFromJson(jsonDecode(jsonEncode(sessionToJson(saved))));

void main() {
  final start = DateTime(2026, 12, 19, 17, 30);

  test('pamięta, że plan wyłączył asystenta', () {
    SavedSession saved(bool enabled) => (
      session: WorkoutSession(
        workout: _workout,
        startedAt: start,
        assistantEnabled: enabled,
      ),
      stepIndex: 0,
      savedAt: start,
    );

    expect(_roundTrip(saved(false)).session.assistantEnabled, isFalse);
    expect(_roundTrip(saved(true)).session.assistantEnabled, isTrue);
  });

  test('pamięta ulgę po przerwie', () {
    final session = WorkoutSession(workout: _workout, startedAt: start);
    final step = _workout.steps.indexWhere((step) => step.recordsResults);
    session.setRelief(
      step,
      const Relief(reduction: 0.125, fullWeightKg: 102.5),
    );
    final restored = _roundTrip((
      session: session,
      stepIndex: 0,
      savedAt: start,
    )).session.reliefFor(step)!;
    expect(restored.reduction, 0.125);
    expect(restored.fullWeightKg, 102.5);
  });

  test('pamięta plan od trenera i lżejszy tydzień', () {
    final restored = _roundTrip((
      session: WorkoutSession(
        workout: _workout,
        startedAt: start,
        assigned: const AssignedWorkout(
          planId: 'plan-trenera',
          planName: 'OHP',
          workoutName: 'Poniedziałek',
          trainer: 'Jan',
        ),
        variant: WorkoutVariant.lighter,
        attemptTargets: const {1: 120},
      ),
      stepIndex: 0,
      savedAt: start,
    )).session;
    final plain = _roundTrip((
      session: WorkoutSession(workout: _workout, startedAt: start),
      stepIndex: 0,
      savedAt: start,
    )).session;

    expect(restored.assigned?.planId, 'plan-trenera');
    expect(restored.assigned?.planName, 'OHP');
    expect(restored.assigned?.workoutName, 'Poniedziałek');
    expect(restored.assigned?.trainer, 'Jan');
    expect(restored.variant, WorkoutVariant.lighter);
    expect(restored.attemptTargets, {1: 120});
    expect(plain.assigned, isNull);
    expect(plain.variant, isNull);
    expect(plain.attemptTargets, isEmpty);
  });

  test('odtwarza wyniki, ciężar docelowy i serie rozgrzewkowe', () {
    final session = WorkoutSession(workout: _workout, startedAt: start)
      ..setTargetWeight(1, 80)
      ..setBodyWeight(81.5)
      ..toggleRampSet(1, 0)
      ..toggleRampSet(1, 2)
      ..logSet(
        1,
        SetResult(measure: Measure.reps, value: 8, weightKg: 80, reserve: 2),
      )
      ..logSet(2, SetResult(measure: Measure.reps, value: 8));
    final saved = _roundTrip((
      session: session,
      stepIndex: 2,
      savedAt: start.add(const Duration(minutes: 20)),
    ));

    final restored = saved.session;
    expect(restored.workout.name, 'Upper');
    expect(restored.startedAt, start);
    expect(saved.savedAt, start.add(const Duration(minutes: 20)));
    expect(saved.stepIndex, 2);
    expect(restored.targetWeightFor(1), 80);
    expect(restored.bodyWeightKg, 81.5);
    expect(
      [for (var i = 0; i < 3; i++) restored.isRampSetDone(1, i)],
      [true, false, true],
    );
    expect(restored.resultsFor(1).single.summary, '8 powt. × 80 kg · RIR 2');
    expect(restored.resultsFor(2), hasLength(1));
    expect(restored.completedSets, 2);
  });

  test('pusty trening zapisuje się zwięźle', () {
    final json = sessionToJson((
      session: WorkoutSession(workout: _workout, startedAt: start),
      stepIndex: 0,
      savedAt: start,
    ));
    final steps = json['steps']! as List<Object?>;
    expect(steps, hasLength(3));
    expect(steps.first, {'results': <Object?>[], 'doneRampSets': <Object?>[]});
  });

  test('zapis niezgodny z zasadami treningu zgłasza błąd', () {
    final session = WorkoutSession(workout: _workout, startedAt: start);
    final json = sessionToJson((
      session: session,
      stepIndex: 0,
      savedAt: start,
    ));
    final steps = json['steps']! as List<Object?>;
    // Trzy serie w ćwiczeniu, które ma tylko dwie.
    (steps[2]! as Map<String, Object?>)['results'] = [
      for (var i = 0; i < 3; i++) {'measure': 'reps', 'value': 8},
    ];
    expect(
      () => sessionFromJson(jsonDecode(jsonEncode(json))),
      throwsA(isA<SessionStateException>()),
    );

    json['steps'] = steps.take(2).toList();
    expect(() => sessionFromJson(json), throwsA(isA<StorageException>()));
  });

  test('zapis z inną kolejnością superserii nie wraca', () {
    final superset = Workout(
      name: 'Barki',
      mainExercises: [
        StrengthExercise(
          name: 'Reverse Fly',
          reps: IntRange.exactly(12),
          sets: 3,
          group: 'S',
        ),
        StrengthExercise(
          name: 'Lateral',
          reps: IntRange.exactly(12),
          sets: 2,
          group: 'S',
        ),
      ],
    );
    final json = jsonDecode(
      jsonEncode(
        sessionToJson((
          session: WorkoutSession(workout: superset, startedAt: start),
          stepIndex: 0,
          savedAt: start,
        )),
      ),
    ) as Map<String, Object?>;
    // Tak zapisałaby to wersja, która nie ustawiała superserii.
    final main =
        (json['workout']! as Map<String, Object?>)['main']! as List<Object?>;
    json['workout'] = {
      ...json['workout']! as Map<String, Object?>,
      'main': main.reversed.toList(),
    };
    expect(
      () => sessionFromJson(json),
      throwsA(
        isA<StorageException>().having(
          (error) => error.message,
          'message',
          contains('Kolejność ćwiczeń'),
        ),
      ),
    );
  });

  test('numer ćwiczenia spoza treningu wskazuje ostatnie', () {
    final json = sessionToJson((
      session: WorkoutSession(workout: _workout, startedAt: start),
      stepIndex: 2,
      savedAt: start,
    ))..['stepIndex'] = 9;
    expect(sessionFromJson(json).stepIndex, 2);
  });
}
