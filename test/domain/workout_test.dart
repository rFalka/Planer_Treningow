import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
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

    test('kopia z nowym identyfikatorem jest osobnym planem', () {
      final plan = TrainingPlan(id: 'a', name: 'Plan', workouts: [workout]);
      final copy = plan.copyWith(id: 'b', name: 'Plan (kopia)');
      expect((copy.id, copy.name), ('b', 'Plan (kopia)'));
      expect(copy.workouts, plan.workouts);
      expect(plan.copyWith(workouts: const []).id, 'a');
    });
  });
}
