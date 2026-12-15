import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/errors.dart';
import '../domain/workout.dart';
import 'json_file_store.dart';
import 'plan_json.dart';

/// Źródło planów treningowych.
///
/// Ma dwie implementacje: przykładowe plany wbudowane w aplikację i plany
/// z kreatora. Pobieranie planu kodem będzie kolejną.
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

/// Plany, które użytkownik może zmieniać.
abstract interface class EditablePlanRepository implements PlanRepository {
  /// Zapisuje nowy plan albo zastępuje plan o tym samym identyfikatorze.
  Future<void> save(TrainingPlan plan);

  Future<void> delete(TrainingPlan plan);
}

/// Własne plany użytkownika na dysku urządzenia, ułożone według nazwy.
class FilePlanRepository implements EditablePlanRepository {
  const FilePlanRepository(this._store);

  final JsonFileStore _store;

  @override
  Future<List<TrainingPlan>> loadAll() async {
    final plans = await _store.readAll(planFromJson);
    return plans
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Future<void> save(TrainingPlan plan) =>
      _store.write(plan.id, planToJson(plan));

  @override
  Future<void> delete(TrainingPlan plan) => _store.delete(plan.id);
}
