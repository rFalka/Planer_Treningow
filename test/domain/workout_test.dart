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

    test('odrzuca pustą nazwę i brak ćwiczeń głównych', () {
      expect(
        () => Workout(name: ' ', mainExercises: [_exercise('Squat')]),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => Workout(
          name: 'A',
          warmUp: [_exercise('Air Squat')],
          mainExercises: const [],
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('TrainingPlan', () {
    final workout = Workout(name: 'A', mainExercises: [_exercise('Squat')]);

    test('późniejsza zmiana przekazanej listy nie zmienia planu', () {
      final workouts = [workout];
      final plan = TrainingPlan(name: 'Plan', workouts: workouts);
      workouts.clear();
      expect(plan.workouts, hasLength(1));
    });

    test('odrzuca pustą nazwę i brak treningów', () {
      expect(
        () => TrainingPlan(name: '', workouts: [workout]),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => TrainingPlan(name: 'Plan', workouts: const []),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
