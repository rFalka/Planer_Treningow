import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/errors.dart';
import '../domain/exercise.dart';
import '../domain/int_range.dart';
import '../domain/ramp_up.dart';
import '../domain/tempo.dart';
import '../domain/workout.dart';
import 'json_fields.dart';

/// Źródło planów treningowych.
///
/// Teraz plany są wbudowane w aplikację. Kreator i pobieranie planu kodem
/// dodadzą kolejne implementacje bez zmian w ekranach.
abstract interface class PlanRepository {
  Future<List<TrainingPlan>> loadAll();
}

/// Plany w plikach JSON dołączonych do aplikacji.
class AssetPlanRepository implements PlanRepository {
  const AssetPlanRepository(this._bundle, {this._paths = defaultPaths});

  static const defaultPaths = [
    'assets/plans/ohp_podciaganie.json',
    'assets/plans/sila_ogolna.json',
  ];

  final AssetBundle _bundle;
  final List<String> _paths;

  @override
  Future<List<TrainingPlan>> loadAll() => Future.wait(_paths.map(_load));

  Future<TrainingPlan> _load(String path) async {
    try {
      return planFromJson(jsonDecode(await _bundle.loadString(path)));
    } on FormatException catch (error) {
      throw StorageException('Plan $path jest uszkodzony.', cause: error);
    } on AppException catch (error) {
      throw StorageException('Plan $path: ${error.message}', cause: error);
    }
  }
}

TrainingPlan planFromJson(Object? json) {
  final fields = JsonFields.of(json);
  return TrainingPlan(
    name: fields.text('name'),
    description: fields.optionalText('description'),
    workouts: fields.objects('workouts').map(_workoutFrom).toList(),
  );
}

Workout _workoutFrom(JsonFields fields) => Workout(
  name: fields.text('name'),
  description: fields.optionalText('description'),
  warmUp: fields.objects('warmUp').map(_exerciseFrom).toList(),
  mainExercises: fields.objects('main').map(_exerciseFrom).toList(),
);

Exercise _exerciseFrom(JsonFields fields) {
  final name = fields.text('name');
  final sets = fields.optionalNumber('sets') ?? 1;
  final rest = Duration(seconds: fields.optionalNumber('restSeconds') ?? 0);
  final perSide = fields.flag('perSide');
  final tracksWeight = fields.flag('weight');
  final reserveTargets = fields.list<int>('reserve');
  final group = fields.optionalText('group');
  final notes = fields.list<String>('notes');

  switch (fields.text('type')) {
    case 'strength':
      final tempo = fields.optionalText('tempo');
      final rampUp = fields.optionalText('rampUp');
      return StrengthExercise(
        name: name,
        reps: IntRange.parse(fields.text('reps')),
        tempo: tempo == null ? null : Tempo.parse(tempo),
        rampUp: rampUp == null
            ? null
            : RampUp.parse(rampUp, barKg: fields.optionalDecimal('barKg')),
        sets: sets,
        rest: rest,
        perSide: perSide,
        tracksWeight: tracksWeight,
        reserveTargets: reserveTargets,
        group: group,
        notes: notes,
      );
    case 'timed':
      return TimedExercise(
        name: name,
        duration: Duration(seconds: fields.number('seconds')),
        sets: sets,
        rest: rest,
        perSide: perSide,
        tracksWeight: tracksWeight,
        reserveTargets: reserveTargets,
        group: group,
        notes: notes,
      );
    case 'distance':
      return DistanceExercise(
        name: name,
        lengths: IntRange.parse(fields.text('lengths')),
        lengthMeters: fields.number('lengthMeters'),
        movement: fields.optionalText('movement'),
        sets: sets,
        rest: rest,
        perSide: perSide,
        tracksWeight: tracksWeight,
        reserveTargets: reserveTargets,
        group: group,
        notes: notes,
      );
    case final type:
      throw StorageException('$name: nieznany typ ćwiczenia „$type”.');
  }
}
