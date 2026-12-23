import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/endurance_equipment.dart';
import 'package:planer_treningow/domain/endurance_protocol.dart';
import 'package:planer_treningow/domain/endurance_result.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/stair_machine.dart';
import 'package:planer_treningow/domain/week_change.dart';
import 'package:planer_treningow/domain/workout_origin.dart';
import 'package:planer_treningow/domain/workout_variant.dart';

// Wspólne dane do testów treningu wytrzymałościowego.

EnduranceProtocol protocol(
  String main, {
  String warmUp = '6 min Z2 → 2 min Z4',
  String coolDown = '8 min Z1',
}) => EnduranceProtocol(
  warmUp: parseProtocolParts(warmUp),
  main: parseProtocolParts(main, isMain: true),
  coolDown: parseProtocolParts(coolDown),
);

EnduranceExercise endurance(
  String main, {
  String name = 'VO2max',
  EnduranceEquipment equipment = EnduranceEquipment.treadmill,
  String equipmentName = '',
  double? incline,
  String warmUp = '6 min Z2 → 2 min Z4',
  String coolDown = '8 min Z1',
  List<String> notes = const [],
  Map<int, String> weeks = const {},
}) => EnduranceExercise(
  name: name,
  equipment: equipment,
  equipmentName: equipmentName,
  incline: incline,
  protocol: protocol(main, warmUp: warmUp, coolDown: coolDown),
  notes: notes,
  changes: [
    for (final MapEntry(key: week, value: text) in weeks.entries)
      WeekChange(
        fromWeek: week,
        intervals: parseProtocolParts(text, isMain: true),
      ),
  ],
);

/// Odcinki wykonane dokładnie według protokołu. Dystans trwa [perMeter]
/// sekund na metr.
List<Lap> lapsOf(EnduranceExercise exercise, {double perMeter = 0.3}) {
  final laps = <Lap>[];
  var start = Duration.zero;
  for (final (index, step) in exercise.protocol.steps.indexed) {
    final duration =
        step.length.duration ??
        Duration(seconds: (step.length.meters! * perMeter).round());
    laps.add((step: index, start: start, duration: duration));
    start += duration;
  }
  return laps;
}

EnduranceResult resultOf(
  EnduranceExercise exercise, {
  DateTime? startedAt,
  double? output,
  double? incline,
  int? stepsPerMinute,
  StairMachine? machine,
  int? effort,
  List<Lap>? laps,
}) => EnduranceResult(
  startedAt: startedAt ?? DateTime(2026, 12, 21, 18),
  laps: laps ?? lapsOf(exercise),
  metric: output == null ? null : exercise.equipment.metric,
  output: output,
  incline: incline,
  stepsPerMinute: stepsPerMinute,
  machine: machine,
  effort: effort,
);

/// Trening z jednym protokołem.
CompletedWorkout enduranceWorkout(
  EnduranceExercise exercise,
  DateTime date, {
  double? output,
  double? incline,
  int? stepsPerMinute,
  StairMachine? machine,
  int? effort,
  WorkoutVariant? variant,
  WorkoutOrigin? origin,
}) => CompletedWorkout(
  workoutName: 'Bieganie',
  startedAt: date,
  finishedAt: date.add(const Duration(hours: 1)),
  variant: variant,
  origin: origin,
  logs: [
    ExerciseLog(
      exerciseName: exercise.name,
      exercise: exercise,
      results: [
        resultOf(
          exercise,
          startedAt: date,
          output: output,
          incline: incline,
          stepsPerMinute: stepsPerMinute,
          machine: machine,
          effort: effort,
        ),
      ],
    ),
  ],
);
