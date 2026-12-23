import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/plan_schedule.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/todays_workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/week_change.dart';
import 'package:planer_treningow/domain/weekday.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_variant.dart';

StrengthExercise _exercise(
  String name, {
  int sets = 1,
  List<int> reserve = const [],
  bool isIsolation = false,
  List<WeekChange> changes = const [],
}) => StrengthExercise(
  name: name,
  reps: IntRange.exactly(5),
  sets: sets,
  reserveTargets: reserve,
  isIsolation: isIsolation,
  changes: changes,
);

/// 7 grudnia 2026 to poniedziałek.
final _start = TrainingWeek.of(DateTime(2026, 12, 7));

DateTime _day(int day) => DateTime(2026, 12, day, 18);

/// Cztery tygodnie akumulacji, deload i dwa tygodnie szczytu z testem.
TrainingPlan _plan({PlanSchedule? schedule}) => TrainingPlan(
  id: 'plan',
  name: 'OHP',
  schedule: schedule,
  blocks: [
    PlanBlock(
      name: 'Akumulacja',
      weeks: 4,
      workouts: [
        Workout(
          name: 'A',
          day: Weekday.monday,
          mainExercises: [
            _exercise(
              'OHP',
              sets: 2,
              reserve: const [2, 1],
              changes: [
                WeekChange(
                  fromWeek: 3,
                  sets: 5,
                  reserveTargets: const [2, 2, 2, 1, 1],
                ),
              ],
            ),
            _exercise(
              'Lateral Raise',
              sets: 3,
              reserve: const [1, 1, 0],
              isIsolation: true,
            ),
          ],
        ),
      ],
    ),
    PlanBlock(
      name: 'Deload',
      weeks: 1,
      isDeload: true,
      workouts: [
        Workout(name: 'A', mainExercises: [_exercise('OHP', sets: 3)]),
      ],
    ),
    PlanBlock(
      name: 'Szczyt',
      weeks: 2,
      workouts: [
        Workout(name: 'A', mainExercises: [_exercise('OHP', sets: 4)]),
      ],
      tests: [
        BlockTest(
          week: 2,
          day: Weekday.friday,
          exercises: [TestedExercise(name: 'OHP', kind: TestKind.oneRepMax)],
        ),
      ],
    ),
  ],
);

void main() {
  group('TrainingPlan', () {
    final workout = Workout(name: 'A', mainExercises: [_exercise('Squat')]);

    test('późniejsza zmiana przekazanej listy nie zmienia planu', () {
      final workouts = [workout];
      final plan = TrainingPlan(id: 'a', name: 'Plan', workouts: workouts);
      workouts.clear();
      expect(plan.workouts, hasLength(1));
    });

    test('odrzuca pustą nazwę', () {
      expect(
        () => TrainingPlan(id: 'a', name: ''),
        throwsA(isA<ValidationException>()),
      );
    });

    test('identyfikator nadaje się na nazwę pliku', () {
      for (final id in ['', '../plan', 'a b', 'ą', 'a' * 65]) {
        expect(
          () => TrainingPlan(id: id, name: 'Plan'),
          throwsA(isA<ValidationException>()),
        );
      }
    });

    group('zmiana treningu a testy', () {
      Workout named(String name, List<String> exercises) => Workout(
        name: name,
        mainExercises: [for (final exercise in exercises) _exercise(exercise)],
      );

      TrainingPlan planned(List<Workout> workouts, List<String> tested) =>
          TrainingPlan(
            id: 'a',
            name: 'Plan',
            workouts: workouts,
            fixedTests: [
              TestDay(
                date: DateTime(2027, 2, 1),
                exercises: [
                  for (final name in tested)
                    TestedExercise(name: name, kind: TestKind.repMax, reps: 3),
                ],
              ),
            ],
          );

      List<String> testedIn(TrainingPlan plan) => [
        for (final exercise in plan.tests.single.exercises) exercise.name,
      ];

      test('nowa nazwa ćwiczenia przechodzi do testu', () {
        final plan = planned(
          [
            named('A', ['OHP', 'Squat']),
          ],
          ['OHP', 'Squat'],
        ).withWorkout(0, 0, named('A', ['Overhead Press', 'Squat']));
        expect(testedIn(plan), ['Overhead Press', 'Squat']);
        expect(plan.tests.single.exercises.first.reps, 3);
        expect(
          plan.workouts.single.steps.first.exercise.name,
          'Overhead Press',
        );
      });

      test('stara nazwa zostaje, dopóki jest w innym treningu', () {
        final first = planned(
          [
            named('A', ['OHP']),
            named('B', ['ohp']),
          ],
          ['OHP'],
        ).withWorkout(0, 0, named('A', ['Overhead Press']));
        expect(testedIn(first), ['OHP']);
        final second = first.withWorkout(0, 1, named('B', ['Overhead Press']));
        expect(testedIn(second), ['Overhead Press']);
      });

      test('usunięcie, dodanie i zmiana kolejności nie ruszają testu', () {
        final plan = planned(
          [
            named('A', ['OHP', 'Squat']),
          ],
          ['OHP'],
        );
        for (final exercises in [
          ['Squat'],
          ['Squat', 'OHP'],
          ['OHP', 'Squat', 'Row'],
        ]) {
          expect(testedIn(plan.withWorkout(0, 0, named('A', exercises))), [
            'OHP',
          ]);
        }
      });

      test('zmiana na nazwę, która już jest w teście, nie dubluje jej', () {
        final plan = planned(
          [
            named('A', ['OHP']),
            named('B', ['Press']),
          ],
          ['OHP', 'Press'],
        ).withWorkout(0, 0, named('A', ['Press']));
        expect(testedIn(plan), ['Press']);
      });
    });

    test('kopia z nowym identyfikatorem jest osobnym planem', () {
      final plan = TrainingPlan(id: 'a', name: 'Plan', workouts: [workout]);
      final copy = plan.copyWith(id: 'b', name: 'Plan (kopia)');
      expect((copy.id, copy.name), ('b', 'Plan (kopia)'));
      expect(copy.workouts, plan.workouts);
      expect(plan.copyWith(name: 'Kopia').id, 'a');
    });
  });

  group('bloki i tygodnie', () {
    final started = _plan(schedule: PlanSchedule(start: _start));

    test('tydzień planu wskazuje blok i miejsce w nim', () {
      final plan = _plan();
      expect(plan.hasWeeks, isTrue);
      expect(plan.weekCount, 7);
      (String, int) place(int number) {
        final week = plan.weekNumbered(number)!;
        expect(week.number, number.clamp(1, 7));
        return (week.block.name, week.weekInBlock);
      }

      expect(place(1), ('Akumulacja', 1));
      expect(place(4), ('Akumulacja', 4));
      expect(place(5), ('Deload', 1));
      expect(place(6), ('Szczyt', 1));
      // Poza planem najbliższy tydzień.
      expect(place(0), ('Akumulacja', 1));
      expect(place(9), ('Szczyt', 2));
      expect(plan.firstWeekOf(2), 6);
    });

    test('zmiany od tygodnia obowiązują do końca bloku', () {
      int setsIn(int number) =>
          _plan().weekNumbered(number)!.workouts.single.workingSets;
      expect(
        [for (var week = 1; week <= 5; week++) setsIn(week)],
        [5, 5, 8, 8, 3],
      );
    });

    test('etap planu zależy od wybranego początku', () {
      final open = TrainingPlan(id: 'a', name: 'Plan');
      expect(open.stageAt(_day(7)), PlanStage.open);
      expect(open.weekAt(_day(7)), isNull);
      expect(_plan().stageAt(_day(7)), PlanStage.unscheduled);
      expect(_plan().weekAt(_day(7))!.number, 1);

      expect(started.stageAt(_day(6)), PlanStage.upcoming);
      expect(started.weekAt(_day(6))!.number, 1);
      expect(started.stageAt(_day(7)), PlanStage.running);
      expect(started.weekAt(_day(27))!.number, 3);
      final lastDay = DateTime(2027, 1, 24, 23);
      expect(started.stageAt(lastDay), PlanStage.running);
      expect(started.weekAt(lastDay)!.number, 7);
      final after = DateTime(2027, 1, 25);
      expect(started.stageAt(after), PlanStage.finished);
      expect(started.weekAt(after)!.number, 7);
      expect(started.weekIn(TrainingWeek.of(after)), isNull);
    });

    test('nowy blok zaczyna się od ostatniego tygodnia poprzedniego', () {
      final next = _plan().blocks.first.next();
      final ohp = next.workouts.single.steps.first.exercise;
      expect((ohp.sets, ohp.reserveText), (5, '2-2-2-1-1'));
      expect(ohp.changes, isEmpty);
      expect(next.weeks, 4);
      expect(next.name, isEmpty);
    });

    test('deload: serie i RIR jak w lżejszym tygodniu, izolacje zostają', () {
      final deload = _plan().blocks.first.deload();
      expect((deload.weeks, deload.isDeload), (1, true));
      final exercises = deload.workouts.single.steps
          .map((step) => step.exercise)
          .toList();
      expect(exercises.map((exercise) => exercise.name), [
        'OHP',
        'Lateral Raise',
      ]);
      expect((exercises[0].sets, exercises[0].reserveText), (3, '4-3-3'));
      expect((exercises[1].sets, exercises[1].reserveText), (2, '3-2'));
      expect(deload.workouts.single.day, Weekday.monday);
    });

    test('test z tygodnia planu ma datę dopiero po wybraniu początku', () {
      expect(_plan().tests, isEmpty);
      expect(started.tests.single.date, DateTime(2027, 1, 22));
      // Powtórzony tydzień przesuwa test o tydzień, a zawody zostają.
      final contest = TestDay(
        date: DateTime(2027, 1, 30),
        exercises: started.tests.single.exercises,
      );
      final repeated = started.copyWith(
        fixedTests: [contest],
        schedule: () => started.schedule!.withRepeated([_start.next]),
      );
      expect(repeated.tests.map((test) => test.date), [
        DateTime(2027, 1, 29),
        DateTime(2027, 1, 30),
      ]);
    });

    test('po skróceniu bloku test zostaje w jego ostatnim tygodniu', () {
      final shorter = started.withBlock(
        2,
        started.blocks[2].copyWith(weeks: () => 1),
      );
      expect(shorter.tests.single.date, DateTime(2027, 1, 15));
    });

    test('nowa nazwa ćwiczenia przechodzi do testu w bloku', () {
      Workout press(int sets) => Workout(
        name: 'A',
        mainExercises: [_exercise('Press', sets: sets)],
      );
      final plan = started
          .withWorkout(
            0,
            0,
            Workout(
              name: 'A',
              mainExercises: [_exercise('Press'), _exercise('Lateral Raise')],
            ),
          )
          .withWorkout(1, 0, press(3))
          .withWorkout(2, 0, press(4));
      expect(plan.tests.single.exercises.single.name, 'Press');
    });

    test('przewidziane treningi zależą od tygodnia', () {
      List<String> sessions(DateTime day) => [
        for (final session in started.sessionsIn(TrainingWeek.of(day)))
          '${session.name} ${session.day.day}',
      ];
      expect(sessions(_day(6)), isEmpty);
      expect(sessions(_day(7)), ['A 7']);
      expect(sessions(DateTime(2027, 1, 4)), ['A 10']);
      // Tydzień testu: niedzielny trening wypada, zostaje test.
      expect(sessions(DateTime(2027, 1, 18)), ['Test 22']);
      expect(sessions(DateTime(2027, 1, 25)), isEmpty);
      expect(_plan().sessionsIn(_start), isEmpty);
    });

    test('w bloku deloadu trening zostaje taki, jak go rozpisano', () {
      final now = DateTime(2027, 1, 5, 18);
      final workout = started.workoutsAt(now).single;
      final today = TodaysWorkout.of(started, workout, now: now);
      expect(today.variant, WorkoutVariant.deload);
      expect(today.workout.name, 'A · deload');
      expect(today.workout.workingSets, 3);
      expect(today.variant!.isReduced, isTrue);
    });

    test('kopia nie ma początku, a nowa wersja od trenera go zachowuje', () {
      expect(started.ownCopy(id: 'b', name: 'B').schedule, isNull);
      final source = PlanSource(originId: 'x', sharedAt: _day(7));
      expect(started.receivedFrom(source, id: 'c').schedule, isNull);
      expect(
        started
            .receivedFrom(source, id: 'c', schedule: started.schedule)
            .schedule,
        started.schedule,
      );
    });

    test('kilka bloków wymaga liczby tygodni w każdym', () {
      expect(
        () => TrainingPlan(
          id: 'a',
          name: 'Plan',
          blocks: [PlanBlock(weeks: 2), PlanBlock()],
        ),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => TrainingPlan(id: 'a', name: 'Plan', blocks: const []),
        throwsA(isA<ValidationException>()),
      );
      for (final weeks in [0, 53]) {
        expect(
          () => PlanBlock(weeks: weeks),
          throwsA(isA<ValidationException>()),
        );
      }
    });
  });
}
