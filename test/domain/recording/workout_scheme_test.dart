import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/recording/workout_scheme.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/workout.dart';

import '../../endurance.dart';

void main() {
  test('norweski 4 × 4 trwa 40 minut, jak opisał go autor', () {
    final norwegian = WorkoutScheme.common.first;
    expect(norwegian.name, 'Norweski 4 × 4');
    expect(norwegian.protocol.time, const Duration(minutes: 40));
    expect(
      norwegian.protocol.outline,
      '6 min → 4 × 4 min, przerwa 3 min → 9 min',
    );
  });

  test('gotowe schematy mają własne nazwy w obu językach', () {
    addTearDown(() => currentLanguage = Language.polish);
    for (final language in Language.values) {
      currentLanguage = language;
      final names = {for (final scheme in WorkoutScheme.common) scheme.name};
      expect(names, hasLength(WorkoutScheme.common.length));
    }
  });

  test('schemat musi mieć nazwę', () {
    final protocol = parseProtocol('4 × 4 min, 3 min');
    expect(
      () => WorkoutScheme('  ', protocol),
      throwsA(isA<ValidationException>()),
    );
    expect(WorkoutScheme(' Schody ', protocol).name, 'Schody');
  });

  test('z planów bierze każdy protokół raz, ze wszystkich bloków', () {
    final stairs = endurance('4 × 4 min, 3 min', name: 'Schody');
    final run = endurance('6 × 2 min, 2 min', name: 'Bieg');
    final same = endurance('4 × 4 min, 3 min', name: 'Schody lżej');
    Workout workoutOf(String name, List<Exercise> exercises) =>
        Workout(name: name, mainExercises: exercises);
    final schemes = WorkoutScheme.fromPlans([
      TrainingPlan(
        id: 'kondycja',
        name: 'Kondycja',
        blocks: [
          PlanBlock(
            weeks: 4,
            workouts: [
              workoutOf('A', [stairs]),
            ],
          ),
          PlanBlock(
            weeks: 4,
            workouts: [
              workoutOf('A', [same]),
              workoutOf('B', [run]),
            ],
          ),
        ],
      ),
    ]);
    expect([for (final scheme in schemes) scheme.name], ['Schody', 'Bieg']);
    expect(schemes.first.protocol, stairs.protocol);
  });
}
