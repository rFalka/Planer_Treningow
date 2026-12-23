import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/plan_share.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/assistant_signals.dart';
import 'package:planer_treningow/domain/comeback.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/formatting.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/plan_notation.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_model.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/workout_variant.dart';
import 'package:planer_treningow/ui/formatting.dart';

final _polishLetters = RegExp('[ąćęłńóśźżĄĆĘŁŃÓŚŹŻ]');

void main() {
  setUp(() => currentLanguage = Language.english);
  tearDown(() => currentLanguage = Language.polish);

  test('język telefonu: polski dla polskiego, inaczej angielski', () {
    expect(Language.forSystem('pl'), Language.polish);
    expect(Language.forSystem('PL'), Language.polish);
    expect(Language.forSystem('en'), Language.english);
    expect(Language.forSystem('uk'), Language.english);
  });

  test('ten sam tekst w obu językach', () {
    expect(tr('Zapisz', 'Save'), 'Save');
    currentLanguage = Language.polish;
    expect(tr('Zapisz', 'Save'), 'Zapisz');
  });

  test('liczby mają kropkę, a wpisany przecinek też działa', () {
    expect(formatWeight(82.5), '82.5');
    expect(formatPercent(0.125), '12.5');
    expect(formatSignedWeight(-2.5), '−2.5 kg');
    expect(TestLoad.parse('82,5 kg').label, '82.5 kg');
    expect(TestLoad.parse('82.5').kilograms, 82.5);
    currentLanguage = Language.polish;
    expect(formatWeight(82.5), '82,5');
  });

  test('jedno powtórzenie i wiele', () {
    expect(formatReps(1), '1 rep');
    expect(formatReps(8), '8 reps');
    expect(formatReps(IntRange.parse('8-10')), '8–10 reps');
    expect(Measure.lengths.format(1), '1 length');
    expect(countOf(1, 'plan', 'plans', 'plans'), '1 plan');
    expect(countOf(22, 'plan', 'plans', 'plans'), '22 plans');
  });

  test('daty mają nazwę miesiąca, żeby nikt nie zamienił go z dniem', () {
    final date = DateTime(2026, 2, 3, 8, 5);
    expect(formatDateTime(date), '3 Feb 2026, 8:05');
    expect(formatShortDate(date, today: date), '3 Feb');
    expect(formatDaysLeft(0), 'today');
    expect(formatDaysLeft(5), 'in 5 days');
  });

  test('nazwy z list nie mają polskich liter', () {
    final labels = [
      for (final value in AppStyle.values) value.label,
      for (final value in AccentColor.values) value.label,
      for (final value in EstimateMethod.values) value.label,
      for (final value in SignalKind.values) value.label,
      for (final value in ProgressionMode.values) value.label,
      for (final value in Measure.values) ...[value.label, value.reserveLabel],
      for (final value in Side.values) ...[
        value.label,
        value.accusative,
        value.genitive,
      ],
      for (final value in EstimateQuality.values) value.description,
      for (final value in TrendDirection.values) value.label,
      for (final value in TestKind.values) value.label,
      for (final value in TaperMode.values) value.label,
      for (final value in TaperPhase.values) value.label,
      for (final value in WorkoutPhase.values) value.label,
      for (final value in WorkoutVariant.values) value.label,
    ];
    expect(labels.where(_polishLetters.hasMatch), isEmpty);
    expect(labels.where((label) => label.trim().isEmpty), isEmpty);
  });

  test('komunikat o błędzie jest po angielsku', () {
    expect(
      () => parseDuration('dwie chwile'),
      throwsA(
        isA<ValidationException>().having(
          (error) => error.message,
          'message',
          startsWith('Cannot read the time'),
        ),
      ),
    );
  });

  test('ulga po przerwie ma pełne zdania', () {
    final back = DateTime(2026, 12, 22);
    final comeback = Comeback.latest([
      back.subtract(const Duration(days: 43)),
      back,
    ], back)!;
    expect(
      comeback.plan,
      'In 7 days −12.5%, then −7.5% and −2.5%, and full weights in week 5.',
    );
  });

  test('kod planu z wiadomości po angielsku wczytuje się po polsku', () {
    final plan = TrainingPlan(
      id: 'p',
      name: 'Plan',
      workouts: [
        Workout(
          name: 'A',
          mainExercises: [
            StrengthExercise(name: 'Squat', reps: IntRange.parse('5')),
          ],
        ),
      ],
    );
    final message = planShareMessage(
      plan,
      sharedAt: DateTime.utc(2026, 12, 22),
      author: 'Jan Kubasiak',
    );
    expect(message, startsWith('Training plan “Plan” from Jan Kubasiak.'));
    expect(message, contains('To add it: Planer Treningów → Workouts'));

    currentLanguage = Language.polish;
    expect(decodePlanCode(message).plan.name, 'Plan');
  });
}
