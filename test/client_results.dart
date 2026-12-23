import 'package:planer_treningow/domain/workout_origin.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/weekday.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';

// Wspólne dane do testów wysyłania wyników trenerowi.

final squat = StrengthExercise(
  name: 'Squat',
  reps: IntRange(4, 6),
  sets: 2,
  tracksWeight: true,
  reserveTargets: const [2],
  notes: const ['Pełny zakres ruchu.'],
);

Workout _workout(String name, [Weekday? day]) =>
    Workout(name: name, day: day, mainExercises: [squat]);

/// Plan od trenera u podopiecznego. Z [days] ma treningi w poniedziałek,
/// środę i piątek, a bez nich trzy treningi bez dnia.
TrainingPlan receivedPlan({
  String id = 'plan-trenera',
  String name = 'Siła',
  String author = 'Jan Kubasiak',
  DateTime? sharedAt,
  bool days = true,
  List<Workout>? workouts,
  List<TestDay> tests = const [],
}) => TrainingPlan(
  id: 'u-podopiecznego-$id',
  name: name,
  workouts:
      workouts ??
      [
        _workout('A', days ? Weekday.monday : null),
        _workout('B', days ? Weekday.wednesday : null),
        _workout('C', days ? Weekday.friday : null),
      ],
  fixedTests: tests,
  source: PlanSource(
    originId: id,
    sharedAt: sharedAt ?? DateTime(2026, 12, 6, 20),
    author: author,
  ),
);

/// Godzinny trening [name] z planu [plan], zaczęty o [start].
CompletedWorkout workoutFrom(
  TrainingPlan plan,
  String name,
  DateTime start, {
  double? bodyWeightKg,
  String comment = '',
  double weightKg = 100,
}) => CompletedWorkout(
  workoutName: name,
  startedAt: start,
  finishedAt: start.add(const Duration(hours: 1)),
  bodyWeightKg: bodyWeightKg,
  comment: comment,
  origin: plan.originOf(name),
  logs: [
    ExerciseLog(
      exerciseName: 'Squat',
      exercise: squat,
      results: [
        SetResult(
          measure: Measure.reps,
          value: 5,
          weightKg: weightKg,
          reserve: 2,
        ),
        SetResult(
          measure: Measure.reps,
          value: 5,
          weightKg: weightKg,
          reserve: 1,
        ),
      ],
    ),
  ],
);

/// Sesja testu z planu [plan].
CompletedWorkout testFrom(TrainingPlan plan, DateTime start) =>
    CompletedWorkout(
      workoutName: 'Test · ${plan.name}',
      startedAt: start,
      finishedAt: start.add(const Duration(hours: 1)),
      origin: plan.originOf(WorkoutOrigin.testName),
      logs: [
        ExerciseLog(
          exerciseName: 'Squat',
          results: [SetResult(measure: Measure.reps, value: 1, weightKg: 140)],
        ),
      ],
    );
