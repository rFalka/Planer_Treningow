import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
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
}
