import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/exercise_library.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';

StrengthExercise _exercise(String name, {int reps = 5}) =>
    StrengthExercise(name: name, reps: IntRange.exactly(reps));

TrainingPlan _plan(String id, List<Exercise> main) => TrainingPlan(
  id: id,
  name: id,
  workouts: [
    Workout(
      name: 'A',
      warmUp: [_exercise('Scapula Pull-up')],
      mainExercises: main,
    ),
  ],
);

void main() {
  final library = ExerciseLibrary([
    _plan('moj', [_exercise('Weighted Pull-up', reps: 3), _exercise('Dips')]),
    _plan('inny', [
      _exercise('weighted pull-up', reps: 8),
      _exercise('Pull-up'),
    ]),
  ], WorkoutPhase.main);

  List<String> names(String query) =>
      library.search(query).map((exercise) => exercise.name).toList();

  test('najpierw nazwy zaczynające się od szukanego tekstu', () {
    expect(names('pull'), ['Pull-up', 'Weighted Pull-up']);
  });

  test('ta sama nazwa pojawia się raz, z pierwszego planu', () {
    final found = library.search('WEIGHTED').single as StrengthExercise;
    expect(found.reps, IntRange.exactly(3));
  });

  test('nie miesza rozgrzewki z częścią główną', () {
    expect(names('scapula'), isEmpty);
  });

  test('pusty lub nieznany tekst nic nie znajduje', () {
    expect(names('  '), isEmpty);
    expect(names('squat'), isEmpty);
  });

  test('podpowiada najwyżej 6 ćwiczeń', () {
    final many = ExerciseLibrary([
      _plan('a', [for (var i = 0; i < 10; i++) _exercise('Press $i')]),
    ], WorkoutPhase.main);
    expect(many.search('press'), hasLength(6));
  });
}
