import '../domain/comeback.dart';
import '../domain/errors.dart';
import '../domain/exercise.dart';
import '../domain/language.dart';
import '../domain/workout.dart';
import '../domain/workout_session.dart';
import 'endurance_json.dart';
import 'history_repository.dart';
import 'json_fields.dart';
import 'plan_json.dart';

/// Trening w toku zapisany na wypadek zamknięcia aplikacji.
///
/// [stepIndex] to ćwiczenie, na którym przerwano, a [savedAt] czas ostatniej
/// zmiany. Trening zakończony bez powrotu kończy się o tej godzinie, a nie
/// w chwili ponownego otwarcia aplikacji.
typedef SavedSession = ({
  WorkoutSession session,
  int stepIndex,
  DateTime savedAt,
});

/// Zapisuje kopię treningu razem z wynikami, bo plan może się później zmienić.
Map<String, Object?> sessionToJson(SavedSession saved) {
  final session = saved.session;
  return {
    'workout': workoutToJson(session.workout),
    'startedAt': session.startedAt.toUtc().toIso8601String(),
    'savedAt': saved.savedAt.toUtc().toIso8601String(),
    'stepIndex': saved.stepIndex,
    'bodyWeightKg': ?session.bodyWeightKg,
    if (!session.assistantEnabled) 'assistant': false,
    'assigned': ?originToJson(session.origin),
    'variant': ?session.variant?.name,
    if (session.attemptTargets.isNotEmpty)
      'attemptTargets': {
        for (final MapEntry(:key, :value) in session.attemptTargets.entries)
          '$key': value,
      },
    'steps': [
      for (final (index, step) in session.workout.steps.indexed)
        {
          'results': [
            for (final result in session.resultsFor(index))
              setResultToJson(result),
          ],
          'targetWeightKg': ?session.targetWeightFor(index),
          // Po zapisaniu wyniku przebieg protokołu jest już w nim.
          if (session.runFor(index) case final run?
              when session.resultsFor(index).isEmpty)
            'run': protocolRunToJson(run),
          if (session.reliefFor(index) case final relief?)
            'relief': {
              'reduction': relief.reduction,
              'fullWeightKg': relief.fullWeightKg,
            },
          'doneRampSets': [
            for (
              var set = 0;
              set < (step.exercise.rampUp?.sets.length ?? 0);
              set++
            )
              if (session.isRampSetDone(index, set)) set,
          ],
        },
    ],
  };
}

/// Odtwarza trening tymi samymi operacjami co w trakcie ćwiczenia, więc
/// zapis łamiący zasady (np. serie ponad plan) zgłosi błąd.
SavedSession sessionFromJson(Object? json) {
  final fields = JsonFields.of(json);
  final workoutFields = fields.object('workout');
  final workout = workoutFromFields(workoutFields);
  // Superseria ustawia się według liczby serii, więc zapis z innej
  // kolejności ćwiczeń nie pasowałby do kroków treningu.
  final savedOrder = [
    for (final exercise in workoutFields.objects('main')) exercise.text('name'),
  ];
  final order = [
    for (final exercise in workout.exercisesIn(WorkoutPhase.main))
      exercise.name,
  ];
  if (savedOrder.join('\u0000') != order.join('\u0000')) {
    throw StorageException(
      tr(
        'Kolejność ćwiczeń zmieniła się od zapisu treningu.',
        'The exercise order has changed since the workout was '
            'saved.',
      ),
    );
  }
  final session = WorkoutSession(
    workout: workout,
    startedAt: fields.dateTime('startedAt'),
    assistantEnabled: fields.optionalFlag('assistant') ?? true,
    origin: originFromFields(fields.optionalObject('assigned')),
    variant: variantFromJson(fields),
    attemptTargets: _attemptTargets(fields),
  );
  if (fields.optionalDecimal('bodyWeightKg') case final kilograms?) {
    session.setBodyWeight(kilograms);
  }
  final steps = fields.objects('steps');
  if (steps.length != workout.steps.length) {
    throw StorageException(
      tr(
        'Liczba zapisanych ćwiczeń nie zgadza się z treningiem.',
        'The number of saved exercises does not match the workout.',
      ),
    );
  }
  for (final (index, step) in steps.indexed) {
    if (step.optionalDecimal('targetWeightKg') case final kilograms?) {
      session.setTargetWeight(index, kilograms);
    }
    if (step.optionalObject('relief') case final relief?) {
      session.setRelief(
        index,
        Relief(
          reduction: relief.decimal('reduction'),
          fullWeightKg: relief.decimal('fullWeightKg'),
        ),
      );
    }
    for (final set in step.list<int>('doneRampSets')) {
      session.toggleRampSet(index, set);
    }
    for (final result in step.objects('results')) {
      session.logSet(index, setResultFrom(result));
    }
    if ((step.optionalObject('run'), workout.steps[index].exercise) case (
      final run?,
      final EnduranceExercise exercise,
    )) {
      session.restoreRun(index, protocolRunFrom(run, exercise));
    }
  }
  return (
    session: session,
    stepIndex: fields.number('stepIndex').clamp(0, workout.steps.length - 1),
    savedAt: fields.dateTime('savedAt'),
  );
}

/// Cele podejść testu; zły wpis pomija się, bo bez niego test działa, tylko
/// bez podpowiedzi ciężaru.
Map<int, double> _attemptTargets(JsonFields fields) {
  final targets = fields.optionalObject('attemptTargets');
  if (targets == null) return const {};
  return {
    for (final key in targets.keys)
      if ((int.tryParse(key), targets.optionalDecimal(key)) case (
        final step?,
        final kg?,
      ))
        step: kg,
  };
}
