import '../domain/errors.dart';
import '../domain/language.dart';
import '../domain/plan_schedule.dart';
import '../domain/training_week.dart';
import 'json_fields.dart';

/// Tydzień zapisuje się datą poniedziałku, bez godziny, żeby w innej strefie
/// czasowej był tym samym tygodniem.
String weekToText(TrainingWeek week) =>
    week.monday.toIso8601String().substring(0, 10);

TrainingWeek weekFromFields(JsonFields fields, String key) =>
    _weekFromText(fields.text(key), key);

TrainingWeek _weekFromText(String text, String key) {
  final date = DateTime.tryParse(text);
  if (date == null) {
    throw StorageException(
      tr('Pole „$key” nie jest datą.', 'The field “$key” is not a date.'),
    );
  }
  return TrainingWeek.of(date);
}

Map<String, Object?> scheduleToJson(PlanSchedule schedule) => {
  'start': weekToText(schedule.start),
  if (schedule.repeated.isNotEmpty) 'repeated': _texts(schedule.repeated),
  if (schedule.passed.isNotEmpty) 'passed': _texts(schedule.passed),
};

List<String> _texts(Set<TrainingWeek> weeks) =>
    weeks.map(weekToText).toList()..sort();

PlanSchedule scheduleFromFields(JsonFields fields) {
  Iterable<TrainingWeek> weeks(String key) =>
      fields.list<String>(key).map((text) => _weekFromText(text, key));
  return PlanSchedule(
    start: weekFromFields(fields, 'start'),
    repeated: weeks('repeated'),
    passed: weeks('passed'),
  );
}
