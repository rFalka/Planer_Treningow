import 'dart:convert';
import 'dart:typed_data';

import '../domain/completed_workout.dart';
import '../domain/errors.dart';
import '../domain/language.dart';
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

/// Dopisek do nazwy planu, który w aplikacji jest już zmieniony.
String get _copySuffix => tr(' (z kopii)', ' (from backup)');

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
    _ => throw StorageException(_notBackup),
  };
  if (fields.number('version') > _version) {
    throw StorageException(
      tr(
        'Kopia pochodzi z nowszej wersji aplikacji. Najpierw ją zaktualizuj.',
        'This backup comes from a newer version of the app. Update '
            'the app first.',
      ),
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

String get _notBackup => tr(
  'Ten plik nie jest kopią zapasową Planera Treningów.',
  'This file is not a Planer Treningów backup.',
);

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

  /// Liczba uszkodzonych wpisów, których nie da się dodać do kopii.
  Future<int> countDamaged() async =>
      (await _plans.loadDamaged()).length +
      (await _history.loadDamaged()).length;

  /// Plany i treningi z kopii, których jeszcze nie ma.
  ///
  /// Plan, który już jest, ale zmieniony, zostaje własną kopią z dopiskiem
  /// w nazwie, żeby obie wersje zostały. Ten sam plan poznaje się po
  /// identyfikatorze, a plan od trenera także po identyfikatorze u trenera.
  /// Trening rozpoznaje się po godzinie rozpoczęcia. Ponowne wczytanie tej
  /// samej kopii nic już nie dodaje.
  Future<BackupAdditions> additionsFrom(
    Backup backup, {
    required String Function(int index) newId,
  }) async {
    final own = await _plans.loadAll();
    final byId = {for (final plan in own) plan.id: plan};
    final byOrigin = {
      for (final plan in own)
        if (plan.source case final source?) source.originId: plan,
    };
    final started = {
      for (final workout in await _history.loadAll())
        workout.startedAt.millisecondsSinceEpoch,
    };
    // Treść planu bez identyfikatora, do porównywania.
    String contentOf(TrainingPlan plan) =>
        jsonEncode(planToJson(plan.copyWith(id: 'x')));
    final contents = own.map(contentOf).toSet();
    TrainingPlan? additionFor(int index, TrainingPlan plan) {
      final existing = byId[plan.id] ?? byOrigin[plan.source?.originId];
      if (existing == null) return plan;
      final copy = plan.ownCopy(
        id: newId(index),
        name: '${plan.name}$_copySuffix',
      );
      final isKnown =
          contentOf(existing) == contentOf(plan) ||
          contents.contains(contentOf(copy));
      return isKnown ? null : copy;
    }

    return (
      plans: [
        for (final (index, plan) in backup.plans.indexed)
          ?additionFor(index, plan),
      ],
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
