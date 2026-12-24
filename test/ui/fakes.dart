import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:planer_treningow/data/client_repository.dart';
import 'package:planer_treningow/data/settings_repository.dart';
import 'package:planer_treningow/data/history_repository.dart';
import 'package:planer_treningow/data/json_store.dart';
import 'package:planer_treningow/data/plan_repository.dart';
import 'package:planer_treningow/data/session_json.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/tempo.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/ui/file_exchange.dart';
import 'package:planer_treningow/ui/text_sharing.dart';

/// Uszkodzone wpisy podstawiane w testach.
mixin FakeDamage implements DamageReport {
  final List<DamagedEntry> damaged = [];

  @override
  Future<List<DamagedEntry>> loadDamaged() async => [...damaged];

  @override
  Future<void> deleteDamaged(DamagedEntry entry) async => damaged.remove(entry);
}

/// Plany w pamięci, które na życzenie zgłaszają błędy zapisu.
class FakePlanRepository with FakeDamage implements EditablePlanRepository {
  FakePlanRepository([List<TrainingPlan> plans = const []])
    : _byId = {for (final plan in plans) plan.id: plan};

  final Map<String, TrainingPlan> _byId;
  int failuresLeft = 0;

  @override
  Future<List<TrainingPlan>> loadAll() async => [..._byId.values];

  @override
  Future<void> save(TrainingPlan plan) async {
    if (failuresLeft > 0) {
      failuresLeft--;
      throw const StorageException('Brak miejsca na dysku.');
    }
    _byId[plan.id] = plan;
  }

  @override
  Future<void> delete(TrainingPlan plan) async => _byId.remove(plan.id);
}

/// Historia w pamięci, która na życzenie zgłasza błędy zapisu.
class FakeHistoryRepository with FakeDamage implements HistoryRepository {
  final List<CompletedWorkout> saved = [];
  int failuresLeft = 0;
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<CompletedWorkout>> loadAll() async => List.of(saved.reversed);

  @override
  Future<void> add(CompletedWorkout workout) async {
    if (failuresLeft > 0) {
      failuresLeft--;
      throw const StorageException('Brak miejsca na dysku.');
    }
    // Jak na dysku: wpis o tej samej godzinie się zastępuje.
    saved.removeWhere((entry) => entry.startedAt == workout.startedAt);
    saved.add(workout);
    _changes.add(null);
  }

  @override
  Future<void> remove(CompletedWorkout workout) async {
    saved.removeWhere((entry) => entry.startedAt == workout.startedAt);
    _changes.add(null);
  }

  /// Trening w toku jako JSON, jak na dysku: odczyt daje nową sesję, a nie
  /// tę samą, którą zmienia ekran treningu.
  Object? unfinishedJson;

  @override
  Future<SavedSession?> loadUnfinished() async {
    final json = unfinishedJson;
    if (json == null) return null;
    try {
      return sessionFromJson(jsonDecode(jsonEncode(json)));
    } on AppException {
      unfinishedJson = null;
      rethrow;
    }
  }

  @override
  Future<void> saveUnfinished(SavedSession saved) async =>
      unfinishedJson = sessionToJson(saved);

  @override
  Future<void> discardUnfinished() async => unfinishedJson = null;
}

/// Podopieczni w pamięci, którzy na życzenie zgłaszają błędy zapisu.
class FakeClientRepository with FakeDamage implements ClientRepository {
  FakeClientRepository([List<Client> clients = const []])
    : _byId = {for (final client in clients) client.id: client};

  final Map<String, Client> _byId;
  int failuresLeft = 0;
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<Client>> loadAll() async =>
      [..._byId.values]..sort((a, b) => a.name.compareTo(b.name));

  @override
  Future<void> save(Client client) async {
    if (failuresLeft > 0) {
      failuresLeft--;
      throw const StorageException('Brak miejsca na dysku.');
    }
    _byId[client.id] = client;
    _changes.add(null);
  }

  @override
  Future<void> delete(Client client) async {
    _byId.remove(client.id);
    _changes.add(null);
  }
}

/// Wygląd w pamięci, który na życzenie zgłasza błędy.
class FakeSettingsRepository implements SettingsRepository {
  AppSettings value = const AppSettings();
  int failuresLeft = 0;
  bool isBroken = false;

  @override
  Future<AppSettings> load() async =>
      isBroken ? throw const StorageException('Plik jest uszkodzony.') : value;

  @override
  Future<void> save(AppSettings settings) async {
    if (failuresLeft > 0) {
      failuresLeft--;
      throw const StorageException('Brak miejsca na dysku.');
    }
    value = settings;
  }
}

/// Pliki w pamięci zamiast okien systemu.
class FakeFileExchange implements FileExchange {
  /// Ostatnio zapisany plik.
  String? savedName;
  Uint8List? saved;

  /// Plik, który „wybierze” użytkownik; `null` oznacza rezygnację.
  Uint8List? toOpen;

  @override
  Future<bool> save(String fileName, Uint8List bytes) async {
    savedName = fileName;
    saved = bytes;
    return true;
  }

  @override
  bool canSend = true;

  /// Ostatnio wysłany obraz.
  Uint8List? sentImage;
  String? sentName;

  @override
  Future<bool> sendImage(String fileName, Uint8List png) async {
    sentName = fileName;
    sentImage = png;
    return true;
  }

  @override
  Future<Uint8List?> open({required String title}) async => toOpen;

  /// Pliki, które „wybierze” użytkownik naraz; `null` oznacza sam [toOpen].
  List<Uint8List>? allToOpen;

  @override
  Future<List<Uint8List>> openAll({required String title}) async =>
      allToOpen ?? [?toOpen];
}

/// Krótki trening: 1 ćwiczenie rozgrzewki na czas i 2 ćwiczenia główne.
final shortWorkout = Workout(
  name: 'Krótki trening',
  warmUp: [
    TimedExercise(name: 'Arm Circles', duration: const Duration(seconds: 30)),
  ],
  mainExercises: [
    StrengthExercise(
      name: 'Squat',
      reps: IntRange(6, 8),
      tempo: Tempo.parse('30x1'),
      sets: 2,
      rest: const Duration(minutes: 3),
      tracksWeight: true,
      reserveTargets: const [2, 1],
      rampUp: RampUp.parse('8 bar, 6 @ 70%', barKg: 20),
      notes: const ['Whole foot on the floor'],
    ),
    DistanceExercise(
      name: 'Farmers Carry',
      lengths: IntRange(3, 4),
      lengthMeters: 10,
      rest: const Duration(seconds: 90),
      tracksWeight: true,
    ),
  ],
);

final shortPlan = TrainingPlan(
  id: 'testowy',
  name: 'Plan testowy',
  workouts: [shortWorkout],
);

/// Schowek i udostępnianie w pamięci.
class FakeTextSharing implements TextSharing {
  /// Zawartość schowka.
  String? clipboard;

  /// Czy przeglądarka odmawia dostępu do schowka.
  bool isDenied = false;

  void _checkAccess() {
    if (isDenied) throw PlatformException(code: 'odmowa');
  }

  /// Ostatnio wysłana wiadomość i jej temat.
  String? sent;
  String? sentSubject;

  @override
  bool canSend = true;

  @override
  Future<void> copy(String text) async {
    _checkAccess();
    clipboard = text;
  }

  @override
  Future<String?> paste() async {
    _checkAccess();
    return clipboard;
  }

  /// Czy użytkownik zamyka okno udostępniania bez wysłania.
  bool isDismissed = false;

  @override
  Future<bool> send(String text, {required String subject}) async {
    if (isDismissed) return false;
    sent = text;
    sentSubject = subject;
    return true;
  }
}
