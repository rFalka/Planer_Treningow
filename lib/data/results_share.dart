import 'dart:math' as math;

import '../domain/client.dart';
import '../domain/language.dart';
import '../domain/training_week.dart';
import 'heart_rate_json.dart';
import 'history_repository.dart';
import 'json_fields.dart';
import 'plan_json.dart';
import 'results_json.dart';
import 'share_code.dart';

/// Kod z wynikami podopiecznego dla trenera, „WYNIKI1.….”.
class ResultsCode extends ShareCode<ClientReport> {
  const ResultsCode();

  @override
  String get marker => 'WYNIKI';

  /// Wersja 2 z aplikacji 0.3.4 dodała wyniki treningu wytrzymałościowego,
  /// 3 z 0.3.7 technik specjalistycznych i różnej liczby serii na stronę, 4
  /// z 0.4.0 ćwiczeń z nowymi elementami protokołu, a 5 z 0.5.0 piramidy
  /// i sumy powtórzeń.
  @override
  int get version => 5;

  @override
  int versionFor(ClientReport content) => [
    1,
    for (final workout in content.workouts)
      for (final log in workout.logs)
        if (log.exercise case final exercise?) codeVersionFor(exercise),
  ].reduce(math.max);

  @override
  String get missingMessage => tr(
    'W tym tekście nie ma kodu z wynikami. Wklej całą wiadomość od '
        'podopiecznego.',
    'There is no results code in this text. Paste the whole message from '
        'your client.',
  );

  @override
  String get incompleteMessage => tr(
    'Kod jest niepełny albo uszkodzony. Skopiuj całą wiadomość od '
        'podopiecznego jeszcze raz.',
    'The code is incomplete or damaged. Copy the whole message from your '
        'client again.',
  );

  @override
  Map<String, Object?> toJson(ClientReport content) => {
    'sender': content.senderId,
    'name': content.name,
    'sentAt': content.sentAt.toUtc().toIso8601String(),
    'workouts': [
      for (final workout in content.workouts)
        completedWorkoutToJson(workout, withNotes: false),
    ],
    if (content.skipped.isNotEmpty)
      'skipped': [
        for (final workout in content.skipped) skippedToJson(workout),
      ],
    if (content.heartRateZones case final zones?) 'zones': zonesToJson(zones),
  };

  @override
  ClientReport fromFields(JsonFields fields) => ClientReport(
    senderId: fields.text('sender'),
    name: fields.text('name'),
    sentAt: fields.dateTime('sentAt'),
    workouts: [
      for (final workout in fields.list<Object>('workouts'))
        completedWorkoutFromJson(workout),
    ],
    skipped: fields.objects('skipped').map(skippedFromFields),
    heartRateZones: zonesFrom(fields.optionalObject('zones')),
  );
}

/// Wiadomość dla trenera: od kogo i z kiedy są wyniki, jak je dodać, a na
/// końcu kod. [describeWeeks] zapisuje daty, np. „14–20 gru”.
String resultsMessage(
  ClientReport report, {
  required String Function(TrainingWeek first, TrainingWeek last) describeWeeks,
}) {
  final weeks = report.weeks;
  final dates = describeWeeks(weeks.last.week, weeks.first.week);
  return [
    tr(
      'Wyniki treningów: ${report.name}, $dates.',
      'Workout results: ${report.name}, $dates.',
    ),
    tr(
      'Żeby je zobaczyć: Planer Treningów → Treningi → „Wklej kod” → wklej '
          'całą tę wiadomość.',
      'To see them: Planer Treningów → Workouts → “Paste a code” → paste this '
          'whole message.',
    ),
    '',
    const ResultsCode().encode(report),
  ].join('\n');
}
