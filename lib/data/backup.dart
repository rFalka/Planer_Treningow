import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../domain/client.dart';
import '../domain/completed_workout.dart';
import '../domain/errors.dart';
import '../domain/language.dart';
import '../domain/result_sharing.dart';
import '../domain/training_plan.dart';
import 'client_repository.dart';
import 'history_repository.dart';
import 'json_fields.dart';
import 'plan_json.dart';
import 'plan_repository.dart';
import 'results_json.dart';

/// Kopia zapasowa: własne plany, cała historia i podopieczni w jednym pliku.
class Backup {
  Backup({
    required List<TrainingPlan> plans,
    required List<CompletedWorkout> history,
    List<Client> clients = const [],
    this.sharing = const ResultSharing.none(),
  }) : plans = List.unmodifiable(plans),
       history = List.unmodifiable(history),
       clients = List.unmodifiable(clients);

  final List<TrainingPlan> plans;
  final List<CompletedWorkout> history;
  final List<Client> clients;

  /// Wysyłanie wyników trenerowi. Dzięki niemu na nowym telefonie trener
  /// rozpoznaje tę samą osobę, a wysłane tygodnie nie czekają znowu.
  final ResultSharing sharing;
}

/// To, czego brakuje w aplikacji, a jest w kopii.
///
/// [clients] to nowe osoby i te, którym kopia dokłada wyniki. [sharing] jest
/// `null`, gdy aplikacja ma już własne.
typedef BackupAdditions = ({
  List<TrainingPlan> plans,
  List<CompletedWorkout> history,
  List<Client> clients,
  ResultSharing? sharing,
});

extension BackupAdditionsInfo on BackupAdditions {
  bool get isEmpty =>
      plans.isEmpty && history.isEmpty && clients.isEmpty && sharing == null;
}

/// Znak rozpoznawczy pliku, żeby nie wczytać przypadkowego JSON-a.
const _format = 'planer-treningow-kopia';

/// Najnowsza wersja kopii. Druga, z aplikacji 0.4.0, i trzecia, z 0.5.0, mają
/// ćwiczenia, których starsza aplikacja nie odczyta.
const _version = 3;

/// Kopia bez takich ćwiczeń zostaje w starszej wersji.
int _versionFor(Backup backup) {
  final workouts = [
    ...backup.history,
    for (final client in backup.clients) ...client.workouts,
  ];
  final codes = [
    for (final plan in backup.plans) codeVersionOf(plan),
    for (final workout in workouts)
      for (final log in workout.logs)
        if (log.exercise case final exercise?) codeVersionFor(exercise),
  ];
  return switch (codes.fold(1, math.max)) {
    >= 5 => 3,
    4 => 2,
    _ => 1,
  };
}

/// Dopisek do nazwy planu, który w aplikacji jest już zmieniony.
String get _copySuffix => tr(' (z kopii)', ' (from backup)');

Uint8List encodeBackup(Backup backup, {required DateTime createdAt}) =>
    utf8.encode(
      jsonEncode({
        'format': _format,
        'version': _versionFor(backup),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'plans': [for (final plan in backup.plans) planToJson(plan)],
        'history': [
          for (final workout in backup.history) completedWorkoutToJson(workout),
        ],
        if (backup.clients.isNotEmpty)
          'clients': [
            for (final client in backup.clients) clientToJson(client),
          ],
        if (backup.sharing != const ResultSharing.none())
          'resultSharing': resultSharingToJson(backup.sharing),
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
    clients: [
      for (final client in fields.list<Object>('clients'))
        clientFromJson(client),
    ],
    sharing: switch (fields.optionalObject('resultSharing')) {
      final saved? => resultSharingFromFields(saved),
      null => const ResultSharing.none(),
    },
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
  const BackupService({
    required this._plans,
    required this._history,
    required this._clients,
  });

  final EditablePlanRepository _plans;
  final HistoryRepository _history;
  final ClientRepository _clients;

  /// Kopia wszystkiego; [sharing] jest w ustawieniach, więc podaje je ekran.
  Future<Backup> create({
    ResultSharing sharing = const ResultSharing.none(),
  }) async => Backup(
    plans: await _plans.loadAll(),
    history: await _history.loadAll(),
    clients: await _clients.loadAll(),
    sharing: sharing,
  );

  /// Liczba uszkodzonych wpisów, których nie da się dodać do kopii.
  Future<int> countDamaged() async =>
      (await _plans.loadDamaged()).length +
      (await _history.loadDamaged()).length +
      (await _clients.loadDamaged()).length;

  /// Plany, treningi i podopieczni z kopii, których jeszcze nie ma.
  ///
  /// Plan, który już jest, ale zmieniony, zostaje własną kopią z dopiskiem
  /// w nazwie, żeby obie wersje zostały. Ten sam plan poznaje się po
  /// identyfikatorze, a plan od trenera także po identyfikatorze u trenera.
  /// Trening rozpoznaje się po godzinie rozpoczęcia, a podopiecznego po
  /// aplikacji, z której wysyła wyniki. Ponowne wczytanie tej samej kopii nic
  /// już nie dodaje. [sharing] to obecne ustawienia wysyłania wyników.
  Future<BackupAdditions> additionsFrom(
    Backup backup, {
    required String Function(int index) newId,
    ResultSharing sharing = const ResultSharing.none(),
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
      clients: _missingClients(backup.clients, await _clients.loadAll()),
      sharing: sharing.senderId == null && backup.sharing.senderId != null
          ? backup.sharing
          : null,
    );
  }

  static List<Client> _missingClients(List<Client> saved, List<Client> own) {
    Client? additionFor(Client client) {
      final existing = own
          .where(
            (other) =>
                other.id == client.id ||
                other.senderIds.any(client.senderIds.contains),
          )
          .firstOrNull;
      if (existing == null) return client;
      final completed = existing.completedWith(client);
      return completed.hasSameResultsAs(existing) ? null : completed;
    }

    return [for (final client in saved) ?additionFor(client)];
  }

  Future<void> add(BackupAdditions additions) async {
    for (final plan in additions.plans) {
      await _plans.save(plan);
    }
    for (final workout in additions.history) {
      await _history.add(workout);
    }
    for (final client in additions.clients) {
      await _clients.save(client);
    }
  }
}
