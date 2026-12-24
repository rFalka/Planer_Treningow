import '../endurance_protocol.dart';
import '../errors.dart';
import '../exercise.dart';
import '../language.dart';
import '../protocol_notation.dart';
import '../training_plan.dart';
import '../workout.dart';

/// Schemat treningu z nazwą: ile trwała rozgrzewka, co było wysiłkiem, a co
/// przerwą, i ile trwało rozchodzenie.
///
/// Analiza pliku kładzie go na zapisie, więc wszystkie treningi tego samego
/// typu dzielą się tak samo i da się je porównać.
class WorkoutScheme {
  WorkoutScheme(String name, this.protocol) : name = name.trim() {
    if (this.name.isEmpty) {
      throw ValidationException(
        tr('Nazwij schemat.', 'Give the scheme a name.'),
      );
    }
  }

  final String name;
  final EnduranceProtocol protocol;

  /// Gotowe schematy. Skąd są, opisuje `docs/analiza-fit.md`.
  static List<WorkoutScheme> get common => [
    WorkoutScheme(
      tr('Norweski 4 × 4', 'Norwegian 4 × 4'),
      parseProtocol('4 × 4 min, 3 min', warmUp: '6 min', coolDown: '9 min'),
    ),
    WorkoutScheme(
      '4 × 8 min',
      parseProtocol('4 × 8 min, 2 min', warmUp: '10 min', coolDown: '5 min'),
    ),
    WorkoutScheme(
      '10 × 1 min',
      parseProtocol('10 × 1 min, 1 min', warmUp: '5 min', coolDown: '5 min'),
    ),
    WorkoutScheme(
      tr('30/15 w seriach', '30/15 in sets'),
      parseProtocol(
        '3 × (13 × 30 s, 15 s), 3 min',
        warmUp: '10 min',
        coolDown: '5 min',
      ),
    ),
    WorkoutScheme(
      tr('Ciągłe 20 min', 'Continuous 20 min'),
      parseProtocol('20 min', warmUp: '10 min', coolDown: '10 min'),
    ),
  ];

  /// Protokoły z planów, każdy raz, pod nazwą ćwiczenia.
  static List<WorkoutScheme> fromPlans(Iterable<TrainingPlan> plans) {
    final schemes = <EnduranceProtocol, WorkoutScheme>{};
    for (final plan in plans) {
      for (final block in plan.blocks) {
        for (final exercise
            in block.workouts
                .expand((workout) => workout.exercisesIn(WorkoutPhase.main))
                .whereType<EnduranceExercise>()) {
          schemes.putIfAbsent(
            exercise.protocol,
            () => WorkoutScheme(exercise.name, exercise.protocol),
          );
        }
      }
    }
    return schemes.values.toList();
  }

  @override
  bool operator ==(Object other) =>
      other is WorkoutScheme &&
      other.name == name &&
      other.protocol == protocol;

  @override
  int get hashCode => Object.hash(name, protocol);
}
