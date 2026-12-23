import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/weekday.dart';
import 'package:planer_treningow/domain/workout.dart';

StrengthExercise _exercise(String name, {int sets = 1}) =>
    StrengthExercise(name: name, reps: IntRange.exactly(5), sets: sets);

void main() {
  group('Workout', () {
    final workout = Workout(
      name: 'A',
      warmUp: [_exercise('Air Squat', sets: 2)],
      mainExercises: [_exercise('Squat', sets: 3), _exercise('RDL', sets: 2)],
    );

    test('układa kroki od rozgrzewki do części głównej', () {
      expect(workout.steps.map((step) => step.exercise.name), [
        'Air Squat',
        'Squat',
        'RDL',
      ]);
      expect(workout.steps.map((step) => step.recordsResults), [
        false,
        true,
        true,
      ]);
    });

    test('nie wlicza rozgrzewki do serii roboczych', () {
      expect(workout.workingSets, 5);
    });

    test('wybiera ćwiczenia z jednej części', () {
      expect(workout.exercisesIn(WorkoutPhase.warmUp).single.name, 'Air Squat');
    });

    test('nie pozwala zmienić listy kroków', () {
      expect(workout.steps.clear, throwsUnsupportedError);
    });

    test('odrzuca pustą nazwę', () {
      expect(() => Workout(name: ' '), throwsA(isA<ValidationException>()));
    });

    test('w budowie może być pusty, ale nie da się go rozpocząć', () {
      final onlyWarmUp = Workout(name: 'A', warmUp: [_exercise('Air Squat')]);
      expect(Workout(name: 'A').canStart, isFalse);
      expect(onlyWarmUp.canStart, isFalse);
      expect(workout.canStart, isTrue);
    });

    test('masa ciała liczy się tylko w części głównej', () {
      StrengthExercise pullUp() => StrengthExercise(
        name: 'Pull-up',
        reps: IntRange.exactly(5),
        usesBodyweight: true,
      );
      expect(workout.usesBodyweight, isFalse);
      expect(Workout(name: 'A', warmUp: [pullUp()]).usesBodyweight, isFalse);
      expect(
        Workout(name: 'A', mainExercises: [pullUp()]).usesBodyweight,
        isTrue,
      );
    });

    test('zmiana nazwy nie rusza ćwiczeń', () {
      final renamed = workout.copyWith(name: 'B', description: 'Opis');
      expect(renamed.name, 'B');
      expect(renamed.description, 'Opis');
      expect(renamed.steps, hasLength(3));
      expect(workout.name, 'A');
    });

    test('dzień zostaje przy zmianie ćwiczeń i nazwy, a da się go zdjąć', () {
      final monday = workout.copyWith(day: () => Weekday.monday);
      expect(monday.day, Weekday.monday);
      expect(monday.copyWith(name: 'B').day, Weekday.monday);
      expect(
        monday.withExercises(WorkoutPhase.warmUp, const []).day,
        Weekday.monday,
      );
      expect(monday.copyWith(day: () => null).day, isNull);
      expect(workout.day, isNull);
    });

    test('podpis łączy dzień z opisem i nie powtarza dnia z nazwy', () {
      String captionOf(String name, {Weekday? day, String description = ''}) =>
          Workout(name: name, day: day, description: description).caption;

      expect(captionOf('A'), isEmpty);
      expect(captionOf('A', description: 'Przysiad'), 'Przysiad');
      expect(captionOf('A', day: Weekday.wednesday), 'Środa');
      expect(
        captionOf('A', day: Weekday.wednesday, description: 'Przysiad'),
        'Środa · Przysiad',
      );
      expect(
        captionOf(
          'Trening B (środa)',
          day: Weekday.wednesday,
          description: 'Przysiad',
        ),
        'Przysiad',
      );
    });

    test('zmiana jednej części nie rusza drugiej', () {
      final changed = workout.withExercises(WorkoutPhase.warmUp, const []);
      expect(changed.exercisesIn(WorkoutPhase.warmUp), isEmpty);
      expect(changed.exercisesIn(WorkoutPhase.main), hasLength(2));
      final other = workout.withExercises(WorkoutPhase.main, [
        _exercise('Deadlift'),
      ]);
      expect(other.steps.map((step) => step.exercise.name), [
        'Air Squat',
        'Deadlift',
      ]);
    });
  });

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
            tests: [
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
        ).withWorkout(0, named('A', ['Overhead Press', 'Squat']));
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
        ).withWorkout(0, named('A', ['Overhead Press']));
        expect(testedIn(first), ['OHP']);
        final second = first.withWorkout(1, named('B', ['Overhead Press']));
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
          expect(testedIn(plan.withWorkout(0, named('A', exercises))), ['OHP']);
        }
      });

      test('zmiana na nazwę, która już jest w teście, nie dubluje jej', () {
        final plan = planned(
          [
            named('A', ['OHP']),
            named('B', ['Press']),
          ],
          ['OHP', 'Press'],
        ).withWorkout(0, named('A', ['Press']));
        expect(testedIn(plan), ['Press']);
      });
    });

    test('kopia z nowym identyfikatorem jest osobnym planem', () {
      final plan = TrainingPlan(id: 'a', name: 'Plan', workouts: [workout]);
      final copy = plan.copyWith(id: 'b', name: 'Plan (kopia)');
      expect((copy.id, copy.name), ('b', 'Plan (kopia)'));
      expect(copy.workouts, plan.workouts);
      expect(plan.copyWith(workouts: const []).id, 'a');
    });
  });
}
