import '../domain/errors.dart';
import '../domain/language.dart';
import '../domain/result_sharing.dart';
import '../domain/skipped_workout.dart';
import '../domain/training_week.dart';
import 'json_fields.dart';

/// Tydzień zapisuje się datą poniedziałku, bez godziny, żeby w innej strefie
/// czasowej był tym samym tygodniem.
String weekToText(TrainingWeek week) =>
    week.monday.toIso8601String().substring(0, 10);

TrainingWeek weekFromFields(JsonFields fields, String key) {
  final date = DateTime.tryParse(fields.text(key));
  if (date == null) {
    throw StorageException(
      tr('Pole „$key” nie jest datą.', 'The field “$key” is not a date.'),
    );
  }
  return TrainingWeek.of(date);
}

Map<String, Object?> skippedToJson(SkippedWorkout workout) => {
  'week': weekToText(workout.week),
  'planId': workout.planId,
  'workout': workout.workoutName,
  if (workout.reason case final reason?) ...{
    'reason': reason.cause.name,
    if (reason.note.isNotEmpty) 'note': reason.note,
  },
};

SkippedWorkout skippedFromFields(JsonFields fields) => SkippedWorkout(
  week: weekFromFields(fields, 'week'),
  planId: fields.text('planId'),
  workoutName: fields.text('workout'),
  reason: switch (fields.optionalText('reason')) {
    // Nieznany powód z nowszej wersji aplikacji to „Inny”.
    final name? => SkipReason(
      SkipCause.values.asNameMap()[name] ?? SkipCause.other,
      fields.optionalText('note') ?? '',
    ),
    null => null,
  },
);

Map<String, Object?> resultSharingToJson(ResultSharing sharing) => {
  'senderId': ?sharing.senderId,
  if (sharing.includesBodyWeight) 'bodyWeight': true,
  if (!sharing.reminds) 'reminds': false,
  if (sharing.sent.isNotEmpty)
    'sent': {
      for (final MapEntry(key: planId, value: mark) in sharing.sent.entries)
        planId: {
          'week': weekToText(mark.week),
          'at': mark.at.toUtc().toIso8601String(),
          if (!mark.isWhole) 'whole': false,
        },
    },
  if (sharing.reasons.isNotEmpty)
    'reasons': [for (final workout in sharing.reasons) skippedToJson(workout)],
};

ResultSharing resultSharingFromFields(JsonFields fields) {
  final sent = fields.optionalObject('sent');
  return ResultSharing(
    senderId: fields.optionalText('senderId'),
    includesBodyWeight: fields.flag('bodyWeight'),
    reminds: fields.optionalFlag('reminds') ?? true,
    sent: {
      if (sent != null)
        for (final planId in sent.keys)
          planId: _markFromFields(sent.object(planId)),
    },
    reasons: fields.objects('reasons').map(skippedFromFields),
  );
}

SentMark _markFromFields(JsonFields fields) => SentMark(
  week: weekFromFields(fields, 'week'),
  at: fields.dateTime('at'),
  isWhole: fields.optionalFlag('whole') ?? true,
);
