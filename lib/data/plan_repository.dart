import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/errors.dart';
import '../domain/language.dart';
import '../domain/training_plan.dart';
import 'json_store.dart';
import 'plan_json.dart';

/// Źródło planów treningowych.
///
/// Ma dwie implementacje: przykładowe plany wbudowane w aplikację i plany
/// z kreatora. Pobieranie planu kodem będzie kolejną.
abstract interface class PlanRepository {
  Future<List<TrainingPlan>> loadAll();
}

/// Plany w plikach JSON dołączonych do aplikacji.
///
/// Uwagi do ćwiczeń są w nich po angielsku, a nazwy i opisy po polsku. Ich
/// angielskie wersje są w osobnym pliku, żeby planu nie trzeba było pisać
/// dwa razy.
class AssetPlanRepository implements PlanRepository {
  const AssetPlanRepository(this._bundle, {this._paths = defaultPaths});

  static const defaultPaths = [
    'assets/plans/ohp_podciaganie.json',
    'assets/plans/sila_ogolna.json',
  ];

  static const _englishPath = 'assets/plans/english.json';

  final AssetBundle _bundle;
  final List<String> _paths;

  @override
  Future<List<TrainingPlan>> loadAll() async {
    final english = switch (currentLanguage) {
      Language.polish => const <String, Object?>{},
      Language.english => jsonDecode(
        await _bundle.loadString(_englishPath),
      ) as Map<String, Object?>,
    };
    return Future.wait(_paths.map((path) => _load(path, english)));
  }

  /// Zamienia teksty z [english], a resztę planu zostawia bez zmian.
  static Object? _translate(Object? json, Map<String, Object?> english) =>
      switch (json) {
        final String text => english[text] ?? text,
        final List<Object?> list => [
          for (final item in list) _translate(item, english),
        ],
        final Map<String, Object?> map => {
          for (final MapEntry(:key, :value) in map.entries)
            key: _translate(value, english),
        },
        _ => json,
      };

  Future<TrainingPlan> _load(String path, Map<String, Object?> english) async {
    try {
      final json = jsonDecode(await _bundle.loadString(path));
      return planFromJson(_translate(json, english));
    } on FormatException catch (error) {
      throw StorageException(
        tr('Plan $path jest uszkodzony.', 'The plan $path is damaged.'),
        cause: error,
      );
    } on AppException catch (error) {
      throw StorageException(
        tr('Plan $path: ${error.message}', 'Plan $path: ${error.message}'),
        cause: error,
      );
    }
  }
}

/// Plany, które użytkownik może zmieniać.
abstract interface class EditablePlanRepository
    implements PlanRepository, DamageReport {
  /// Zapisuje nowy plan albo zastępuje plan o tym samym identyfikatorze.
  Future<void> save(TrainingPlan plan);

  Future<void> delete(TrainingPlan plan);
}

/// Własne plany użytkownika zapisane w [JsonStore], ułożone według nazwy.
class StoredPlanRepository implements EditablePlanRepository {
  const StoredPlanRepository(this._store);

  final JsonStore _store;

  @override
  Future<List<TrainingPlan>> loadAll() async {
    final plans = await _store.readSound(planFromJson);
    return plans
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Future<void> save(TrainingPlan plan) =>
      _store.write(plan.id, planToJson(plan));

  @override
  Future<void> delete(TrainingPlan plan) => _store.delete(plan.id);

  @override
  Future<List<DamagedEntry>> loadDamaged() => _store.findDamaged(planFromJson);

  @override
  Future<void> deleteDamaged(DamagedEntry entry) => _store.delete(entry.name);
}
