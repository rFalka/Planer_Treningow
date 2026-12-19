import 'dart:convert';
import 'dart:typed_data';

import '../domain/completed_workout.dart';
import '../domain/errors.dart';
import '../domain/workout.dart';
import 'history_repository.dart';
import 'json_fields.dart';
import 'plan_json.dart';
import 'plan_repository.dart';

/// Kopia zapasowa: własne plany i cała historia w jednym pliku.
class Backup {
  Backup({
    required List<TrainingPlan> plans,
    required List<CompletedWorkout> history,
  }) : plans = List.unmodifiable(plans),
       history = List.unmodifiable(history);

  final List<TrainingPlan> plans;
  final List<CompletedWorkout> history;
}

/// To, czego brakuje w aplikacji, a jest w kopii.
typedef BackupAdditions = ({
  List<TrainingPlan> plans,
  List<CompletedWorkout> history,
});

/// Znak rozpoznawczy pliku, żeby nie wczytać przypadkowego JSON-a.
const _format = 'planer-treningow-kopia';
const _version = 1;

Uint8List encodeBackup(Backup backup, {required DateTime createdAt}) =>
    utf8.encode(
      jsonEncode({
        'format': _format,
        'version': _version,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'plans': [for (final plan in backup.plans) planToJson(plan)],
        'history': [
          for (final workout in backup.history) completedWorkoutToJson(workout),
        ],
      }),
    );

Backup decodeBackup(Uint8List bytes) {
  final Object? json;
  try {
    json = jsonDecode(utf8.decode(bytes));
  } on FormatException catch (error) {
    throw StorageException(_notBackup, cause: error);
  }
  final fields = switch (json) {
    final Map<String, Object?> map when map['format'] == _format => JsonFields(
      map,
    ),
    _ => throw const StorageException(_notBackup),
  };
  if (fields.number('version') > _version) {
    throw const StorageException(
      'Kopia pochodzi z nowszej wersji aplikacji. Najpierw ją zaktualizuj.',
    );
  }
  return Backup(
    plans: [
      for (final plan in fields.list<Object>('plans')) planFromJson(plan),
    ],
    history: [
      for (final workout in fields.list<Object>('history'))
        completedWorkoutFromJson(workout),
    ],
  );
}

const _notBackup = 'Ten plik nie jest kopią zapasową Planera Treningów.';

/// Tworzenie i wczytywanie kopii.
///
/// Wczytanie tylko dodaje: niczego w aplikacji nie zmienia ani nie usuwa,
/// więc pomyłkowe wczytanie starej kopii nie cofnie nowszych zmian.
class BackupService {
  const BackupService({required this._plans, required this._history});

  final EditablePlanRepository _plans;
  final HistoryRepository _history;

  Future<Backup> create() async =>
      Backup(plans: await _plans.loadAll(), history: await _history.loadAll());

  /// Plany i treningi z kopii, których jeszcze nie ma.
  ///
  /// Plan o tym samym identyfikatorze, ale zmieniony, dostaje nowy
  /// identyfikator i dopisek w nazwie, żeby obie wersje zostały. Trening
  /// rozpoznaje się po godzinie rozpoczęcia.
  Future<BackupAdditions> additionsFrom(
    Backup backup, {
    required String Function(int index) newId,
  }) async {
    final plans = {for (final plan in await _plans.loadAll()) plan.id: plan};
    final started = {
      for (final workout in await _history.loadAll())
        workout.startedAt.millisecondsSinceEpoch,
    };
    String asText(TrainingPlan plan) => jsonEncode(planToJson(plan));
    return (
      plans: [
        for (final (index, plan) in backup.plans.indexed)
          switch (plans[plan.id]) {
            null => plan,
            final existing when asText(existing) == asText(plan) => null,
            _ => plan.copyWith(
              id: newId(index),
              name: '${plan.name} (z kopii)',
            ),
          },
      ].nonNulls.toList(),
      history: [
        for (final workout in backup.history)
          if (!started.contains(workout.startedAt.millisecondsSinceEpoch))
            workout,
      ],
    );
  }

  Future<void> add(BackupAdditions additions) async {
    for (final plan in additions.plans) {
      await _plans.save(plan);
    }
    for (final workout in additions.history) {
      await _history.add(workout);
    }
  }
}
