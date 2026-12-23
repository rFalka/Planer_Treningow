import '../domain/result_sharing.dart';
import '../domain/skipped_workout.dart';
import 'json_fields.dart';
import 'week_json.dart';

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
  if (!sharing.includesHeartRate) 'heartRate': false,
  if (!sharing.reminds) 'reminds': false,
  if (sharing.sent.isNotEmpty)
    'sent': {
      for (final MapEntry(key: planId, value: mark) in sharing.sent.entries)
        planId: {
          'week': weekToText(mark.week),
          'at': mark.at.toUtc().toIso8601String(),
          if (!mark.isWhole) 'whole': false,
          if (mark.heartRatesAt != mark.at)
            'heartRatesAt': mark.heartRatesAt.toUtc().toIso8601String(),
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
    includesHeartRate: fields.optionalFlag('heartRate') ?? true,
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
  heartRatesAt: fields.has('heartRatesAt')
      ? fields.dateTime('heartRatesAt')
      : null,
);
