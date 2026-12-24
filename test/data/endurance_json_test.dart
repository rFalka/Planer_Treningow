import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/history_repository.dart';
import 'package:planer_treningow/data/plan_json.dart';
import 'package:planer_treningow/data/plan_share.dart';
import 'package:planer_treningow/data/results_share.dart';
import 'package:planer_treningow/data/session_json.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/endurance_equipment.dart';
import 'package:planer_treningow/domain/endurance_result.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/stair_machine.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';

import '../endurance.dart';

final _day = DateTime(2026, 12, 23, 18);

DateTime _at(int seconds) => _day.add(Duration(seconds: seconds));

/// Przepuszcza dane przez tekst, jak zapis do pliku.
Object? _file(Object? json) => jsonDecode(jsonEncode(json));

final _vo2max = endurance(
  '3 × (8 × 30 s 12,5 km/h, 30 s Z1), 3 min Z1',
  incline: 1.5,
  notes: const ['Równe tempo.'],
  weeks: {2: '4-6-4 min Z4, 2 min Z1', 5: '40 min 70%'},
);

TrainingPlan _plan(List<Exercise> exercises) => TrainingPlan(
  id: 'plan',
  name: 'Plan',
  workouts: [Workout(name: 'A', mainExercises: exercises)],
);

void main() {
  tearDown(() => currentLanguage = Language.polish);

  group('plan', () {
    test('protokół wraca taki sam, także w drugim języku', () {
      for (final language in Language.values) {
        currentLanguage = language;
        final json = _file(planToJson(_plan([_vo2max])));
        currentLanguage = Language.polish;
        final read =
            planFromJson(json).workouts.single
                    .exercisesIn(WorkoutPhase.main)
                    .single
                as EnduranceExercise;
        expect(read.name, 'VO2max');
        expect(read.equipment, EnduranceEquipment.treadmill);
        expect(read.incline, 1.5);
        expect(read.notes, ['Równe tempo.']);
        expect(read.protocol, _vo2max.protocol);
        for (final week in [2, 5]) {
          expect(read.inWeek(week).goal, _vo2max.inWeek(week).goal);
        }
      }
    });

    test('sprzęt spoza listy zachowuje nazwę', () {
      EnduranceExercise read(Map<String, Object?> json) =>
          planFromJson(_file(json)).workouts.single
                  .exercisesIn(WorkoutPhase.main)
                  .single
              as EnduranceExercise;
      final json = planToJson(
        _plan([
          endurance(
            '10 min',
            equipment: EnduranceEquipment.other,
            equipmentName: 'Orbitrek',
          ),
        ]),
      );
      expect(read(json).equipmentLabel, 'Orbitrek');
      // Sprzęt, który doda dopiero nowsza wersja aplikacji.
      final newer = jsonDecode(
        jsonEncode(json)
            .replaceFirst('"other"', '"jacobsLadder"')
            .replaceFirst('"equipmentName":"Orbitrek",', ''),
      ) as Map<String, Object?>;
      expect(read(newer).equipment, EnduranceEquipment.other);
      expect(read(newer).equipmentLabel, 'jacobsLadder');
    });

    test('kod z protokołem wymaga nowej wersji aplikacji', () {
      final squat = StrengthExercise(name: 'Squat', reps: IntRange.exactly(5));
      expect(
        encodePlanCode(_plan([squat]), sharedAt: _day),
        startsWith('PLANER1.'),
      );
      final code = encodePlanCode(_plan([squat, _vo2max]), sharedAt: _day);
      expect(code, startsWith('PLANER2.'));
      final read = decodePlanCode(code).plan.workouts.single;
      expect(read.exercisesIn(WorkoutPhase.main).last.goal, _vo2max.goal);
    });
  });

  group('nowe elementy z wersji 0.4.0', () {
    const mains = [
      '3 × (5 × (30 s Z1 + 20 s Z3 + 10 s na maksa)), między seriami 2 min',
      '6 × 2 min, 2 min Z1 → przerwa 4 min Z1 → 20 min Z2',
      '4 × 30 s na maksa, 4 min 30 s Z1',
      '3 × 10 min RPE 7, 3 min RPE 2',
      '2 × 20 min 95% FTP, 5 min 50% FTP',
    ];

    test('wracają z pliku i z kodu bez zmian', () {
      for (final main in mains) {
        final plan = _plan([
          endurance(main, weeks: {2: '(10 min Z2 + 10 min Z3)'}),
        ]);
        for (final read in [
          planFromJson(_file(planToJson(plan))),
          decodePlanCode(encodePlanCode(plan, sharedAt: _day)).plan,
        ]) {
          final exercise =
              read.workouts.single.exercisesIn(WorkoutPhase.main).single
                  as EnduranceExercise;
          expect(exercise.protocol, endurance(main).protocol, reason: main);
          expect(exercise.inWeek(2).goal, '(10 min Z2 + 10 min Z3)');
        }
      }
    });

    test('starsza aplikacja prosi przy nich o aktualizację', () {
      for (final main in mains) {
        expect(codeVersionFor(endurance(main)), 4, reason: main);
      }
      expect(
        codeVersionFor(endurance('10 min', warmUp: '3 min RPE 3')),
        4,
        reason: 'nowa miara w rozgrzewce',
      );
      expect(
        codeVersionFor(
          endurance('10 min', weeks: {3: '4 × 20 s na maksa, 2 min'}),
        ),
        4,
        reason: 'nowa miara od 3. tygodnia',
      );
      expect(codeVersionFor(_vo2max), 2);
      final code = encodePlanCode(
        _plan([endurance(mains.first)]),
        sharedAt: _day,
      );
      expect(code, startsWith('PLANER4.'));
    });
  });

  group('wynik', () {
    final workout = enduranceWorkout(
      endurance('6 × 2 min, 2 min Z1', incline: 18, notes: const ['Uwaga.']),
      _day,
      output: 5.5,
      incline: 18,
      effort: 9,
    );

    EnduranceResult resultIn(CompletedWorkout workout) =>
        workout.logs.single.results.single as EnduranceResult;

    test('wraca z odcinkami, prędkością i RPE', () {
      final read = completedWorkoutFromJson(
        _file(completedWorkoutToJson(workout)),
      );
      final result = resultIn(read);
      expect(result.summary, resultIn(workout).summary);
      expect(result.laps, resultIn(workout).laps);
      expect(result.startedAt, _day);
      expect(read.logs.single.exercise?.goal, '6 × 2 min, przerwa 2 min Z1');
    });

    test('schody zapisują też kroki na minutę', () {
      final stairs = enduranceWorkout(
        endurance('40 min', equipment: EnduranceEquipment.stairs),
        _day,
        output: 8,
        stepsPerMinute: 82,
        machine: StairMachine.technogymClimb,
      );
      final read = completedWorkoutFromJson(
        _file(completedWorkoutToJson(stairs)),
      );
      expect(resultIn(read).stepsPerMinute, 82);
      expect(resultIn(read).machine, StairMachine.technogymClimb);
      expect(resultIn(read).metric, EnduranceMetric.level);
    });

    test('uszkodzone odcinki dają błąd odczytu', () {
      final text = jsonEncode(completedWorkoutToJson(workout));
      final damaged = text.replaceFirst('"laps":[0,0,360,', '"laps":[0,360,');
      expect(damaged, isNot(text));
      expect(
        () => completedWorkoutFromJson(jsonDecode(damaged)),
        throwsA(isA<StorageException>()),
      );
    });

    test('kod dla trenera ma wersję 2 tylko z wytrzymałością', () {
      ClientReport report(CompletedWorkout workout) => ClientReport(
        senderId: 'abcdefgh',
        name: 'Anna',
        sentAt: _day,
        workouts: [workout],
      );
      final code = const ResultsCode().encode(report(workout));
      expect(code, startsWith('WYNIKI2.'));
      final read = const ResultsCode().decode(code).workouts.single;
      expect(resultIn(read).summary, resultIn(workout).summary);
      expect(read.logs.single.exercise?.notes, isEmpty);
    });
  });

  group('trening w toku', () {
    final exercise = endurance('2 × 1 min, 30 s', warmUp: '', coolDown: '');

    WorkoutSession session() => WorkoutSession(
      workout: Workout(name: 'A', mainExercises: [exercise]),
      startedAt: _day,
    );

    WorkoutSession reopen(WorkoutSession session) => sessionFromJson(
      _file(sessionToJson((session: session, stepIndex: 0, savedAt: _at(100)))),
    ).session;

    test('protokół rusza z tego samego miejsca', () {
      final before = session();
      before.startRun(0, _at(0))
        ..advance(_at(70))
        ..pause(_at(80))
        ..resume(_at(85));
      final run = reopen(before).runFor(0)!;
      expect(run.index, 1);
      expect(run.remainingAt(_at(90)), const Duration(seconds: 5));
      expect(run.laps, before.runFor(0)!.laps);
      // Odcinki, które minęły przy zamkniętej aplikacji, dolicza zegar.
      run.advance(_at(1000));
      expect(run.isFinished, isTrue);
      expect(run.laps, hasLength(3));
    });

    test('pauza trwa także po zamknięciu aplikacji', () {
      final before = session();
      before.startRun(0, _at(0)).pause(_at(20));
      final run = reopen(before).runFor(0)!;
      expect(run.isPaused, isTrue);
      expect(run.remainingAt(_at(5000)), const Duration(seconds: 40));
    });

    test('zakończony protokół czeka na wynik, a zapisany już nie', () {
      final before = session();
      final run = before.startRun(0, _at(0))..advance(_at(500));
      expect(reopen(before).runFor(0)?.isFinished, isTrue);
      before.logSet(0, resultOf(exercise, laps: run.laps, output: 12));
      final after = reopen(before);
      expect(after.runFor(0), isNull);
      expect(after.resultsFor(0).single.summary, '2 min 30 s · 12 km/h');
    });
  });
}
