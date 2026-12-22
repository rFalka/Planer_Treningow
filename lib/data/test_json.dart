import '../domain/errors.dart';
import '../domain/language.dart';
import '../domain/strength_test.dart';
import 'json_fields.dart';

Map<String, Object?> testDayToJson(TestDay test) => {
  'date': _dateText(test.date),
  'taper': test.taper.name,
  'exercises': [
    for (final exercise in test.exercises)
      {
        'name': exercise.name,
        'kind': exercise.kind.name,
        if (exercise.kind == TestKind.repMax) 'reps': exercise.reps,
        'loadKg': ?exercise.load?.kilograms,
        'loadPercent': ?exercise.load?.percent,
      },
  ],
};

/// Test z pliku; `null`, gdy nie zostało w nim żadne zrozumiałe ćwiczenie
/// (np. same rodzaje testu z nowszej wersji). Nieznany taper to własny, żeby
/// aplikacja nie zmieniała treningów, których zasad nie zna.
TestDay? testDayFromFields(JsonFields fields) {
  final date = DateTime.tryParse(fields.text('date'));
  if (date == null) {
    throw StorageException(
      tr(
        'Pole „date” testu nie jest datą.',
        'The “date” field of the test is not a date.',
      ),
    );
  }
  final exercises = [
    for (final exercise in fields.objects('exercises')) ?_exercise(exercise),
  ];
  if (exercises.isEmpty) return null;
  return TestDay(
    date: date,
    taper:
        TaperMode.values.asNameMap()[fields.optionalText('taper')] ??
        TaperMode.own,
    exercises: exercises,
  );
}

TestedExercise? _exercise(JsonFields fields) {
  final kind = TestKind.values.asNameMap()[fields.optionalText('kind')];
  if (kind == null) return null;
  final kg = fields.optionalDecimal('loadKg');
  final percent = fields.optionalDecimal('loadPercent');
  return TestedExercise(
    name: fields.text('name'),
    kind: kind,
    reps: fields.optionalNumber('reps') ?? 1,
    load: kg != null
        ? TestLoad.kilograms(kg)
        : percent != null
        ? TestLoad.percent(percent)
        : null,
  );
}

String _dateText(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
