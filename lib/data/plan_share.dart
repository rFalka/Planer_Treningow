import 'dart:convert';

import 'package:archive/archive.dart';

import '../domain/errors.dart';
import '../domain/language.dart';
import '../domain/workout.dart';
import 'json_fields.dart';
import 'plan_json.dart';

/// Kod planu ma postać „PLANER1.” + plan w JSON-ie skompresowany zlibem
/// i zapisany w base64url + „.”. Cyfra to wersja formatu, a kropka na końcu
/// pozwala odróżnić ucięty kod od całego. Suma kontrolna zliba wykrywa
/// zmienione znaki.
const _marker = 'PLANER';
const _formatVersion = 1;
const _end = '.';

StorageException get _incomplete => StorageException(
  tr(
    'Kod jest niepełny albo uszkodzony. Skopiuj całą wiadomość od trenera '
        'jeszcze raz.',
    'The code is incomplete or damaged. Copy the whole message from your '
        'coach again.',
  ),
);

/// Plan odczytany z kodu. Jego `id` to identyfikator planu u trenera.
typedef SharedPlan = ({TrainingPlan plan, PlanSource source});

/// Kod planu do wysłania klientowi.
String encodePlanCode(
  TrainingPlan plan, {
  required DateTime sharedAt,
  String author = '',
}) {
  final json = {
    // Plan od trenera udostępnia się jako jego własny, bez śladu źródła.
    'plan': planToJson(plan.ownCopy(id: plan.id, name: plan.name)),
    'sharedAt': sharedAt.toUtc().toIso8601String(),
    if (author.trim().isNotEmpty) 'author': author.trim(),
  };
  final compressed = const ZLibEncoder().encodeBytes(
    utf8.encode(jsonEncode(json)),
    level: 9,
  );
  final data = base64Url.encode(compressed).replaceAll('=', '');
  return '$_marker$_formatVersion.$data$_end';
}

/// Wiadomość dla klienta: kilka słów, jak dodać plan, a na końcu kod.
String planShareMessage(
  TrainingPlan plan, {
  required DateTime sharedAt,
  String author = '',
}) => [
  tr(
    'Plan treningowy „${plan.name}”'
        '${author.trim().isEmpty ? '' : ' od ${author.trim()}'}.',
    'Training plan '
        '“${plan.name}”${author.trim().isEmpty ? '' : ' from ${author.trim()}'}.',
  ),
  tr(
    'Żeby go dodać: Planer Treningów → Treningi → „Dodaj plan z kodu” → '
        'wklej całą tę wiadomość.',
    'To add it: Planer Treningów → Workouts → “Add a plan from '
        'a code” → paste this whole message.',
  ),
  '',
  encodePlanCode(plan, sharedAt: sharedAt, author: author),
].join('\n');

/// Odczytuje plan z dowolnego tekstu z kodem, np. z całej wklejonej
/// wiadomości. Komunikatory potrafią łamać długi kod na wiersze, więc
/// odstępy w kodzie się pomija.
SharedPlan decodePlanCode(String text) {
  final match = RegExp('$_marker(\\d+)\\.').firstMatch(text);
  if (match == null) {
    throw StorageException(
      tr(
        'W tym tekście nie ma kodu planu. Wklej całą wiadomość od trenera.',
        'There is no plan code in this text. Paste the whole '
            'message from your coach.',
      ),
    );
  }
  // Liczba, która nie mieści się w `int`, też nie jest znaną wersją.
  final version = int.tryParse(match.group(1)!);
  if (version == null || version > _formatVersion) {
    throw StorageException(
      tr(
        'Kod pochodzi z nowszej wersji aplikacji. Zaktualizuj Planer '
            'Treningów i wklej go jeszcze raz.',
        'This code comes from a newer version of the app. Update '
            'Planer Treningów and paste it again.',
      ),
    );
  }
  final rest = text.substring(match.end).replaceAll(RegExp(r'\s'), '');
  final end = rest.indexOf(_end);
  if (end <= 0) throw _incomplete;
  final data = rest.substring(0, end);
  if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(data)) throw _incomplete;

  final Object? json;
  try {
    final bytes = const ZLibDecoder().decodeBytes(
      base64Url.decode(base64Url.normalize(data)),
      verify: true,
      throwOnError: true,
    );
    json = jsonDecode(utf8.decode(bytes));
  } on Exception {
    throw _incomplete;
  }
  final fields = JsonFields.of(json);
  final plan = planFromFields(fields.object('plan'));
  return (
    plan: plan,
    source: PlanSource(
      originId: plan.id,
      sharedAt: fields.dateTime('sharedAt'),
      author: fields.optionalText('author') ?? '',
    ),
  );
}

/// Co stanie się po dodaniu planu z kodu.
enum PlanImportKind {
  /// Nowy plan.
  added,

  /// Nowsza wersja planu, który już jest.
  updated,

  /// Ta sama wersja, którą już się ma.
  same,

  /// Starsza wersja niż ta, którą się ma.
  older,
}

/// Plan z kodu przygotowany do zapisu: nowy albo zastępujący poprzednią
/// wersję od tego samego trenera.
class PlanImport {
  PlanImport._({required this.plan, required this.existing});

  /// Dopasowuje plan z kodu do planów użytkownika. Nowy plan dostaje
  /// [newId], a aktualizacja zachowuje identyfikator poprzedniej wersji.
  factory PlanImport.of(
    SharedPlan shared, {
    required List<TrainingPlan> ownPlans,
    required String newId,
  }) {
    final existing = ownPlans
        .where((plan) => plan.source?.originId == shared.source.originId)
        .firstOrNull;
    return PlanImport._(
      plan: shared.plan.receivedFrom(shared.source, id: existing?.id ?? newId),
      existing: existing,
    );
  }

  /// Plan do zapisania, już z informacją o trenerze.
  final TrainingPlan plan;

  /// Poprzednia wersja tego planu; `null`, gdy plan jest nowy.
  final TrainingPlan? existing;

  PlanSource get source => plan.source!;

  PlanImportKind get kind {
    final previous = existing?.source?.sharedAt;
    if (previous == null) return PlanImportKind.added;
    final comparison = source.sharedAt.compareTo(previous);
    return comparison > 0
        ? PlanImportKind.updated
        : comparison == 0
        ? PlanImportKind.same
        : PlanImportKind.older;
  }
}
