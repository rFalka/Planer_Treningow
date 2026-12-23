import 'assigned_workout.dart';
import 'errors.dart';
import 'exercise.dart';
import 'exercise_blocks.dart';
import 'language.dart';
import 'strength_test.dart';
import 'training_week.dart';
import 'weekday.dart';

enum WorkoutPhase {
  warmUp('Rozgrzewka', 'Warm-up'),
  main('Część główna', 'Main part');

  const WorkoutPhase(this._polish, this._english);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
}

/// Jeden krok treningu: ćwiczenie razem z częścią, do której należy.
class WorkoutStep {
  const WorkoutStep(this.phase, this.exercise);

  final WorkoutPhase phase;
  final Exercise exercise;

  /// W rozgrzewce nie zapisuje się wyników.
  bool get recordsResults => phase == WorkoutPhase.main;
}

/// Jednostka treningowa złożona z rozgrzewki i ćwiczeń głównych.
///
/// Trening w budowie może nie mieć jeszcze ćwiczeń. Da się go zapisać, ale
/// nie rozpocząć: patrz [canStart].
class Workout {
  Workout({
    required this.name,
    this.description = '',
    this.day,
    List<Exercise> warmUp = const [],
    List<Exercise> mainExercises = const [],
  }) : steps = List.unmodifiable([
         for (final exercise in warmUp)
           WorkoutStep(WorkoutPhase.warmUp, exercise),
         for (final exercise in mainExercises.withSupersetsOrdered())
           WorkoutStep(WorkoutPhase.main, exercise),
       ]) {
    if (name.trim().isEmpty) {
      throw ValidationException(
        tr('Trening musi mieć nazwę.', 'The workout must have a name.'),
      );
    }
  }

  final String name;
  final String description;

  /// Dzień, na który trening jest przewidziany; `null`, gdy można go zrobić
  /// dowolnego dnia. Dzień niczego nie blokuje: mówi tylko, kiedy tydzień
  /// jest gotowy do wysłania trenerowi.
  final Weekday? day;

  /// Dzień i opis pod nazwą, np. „Środa · Nacisk na przysiad”. Dnia nie
  /// powtarza, gdy jest już w nazwie.
  String get caption => [
    if (day case final day?
        when !name.toLowerCase().contains(day.label.toLowerCase()))
      day.label,
    if (description.isNotEmpty) description,
  ].join(' · ');

  /// Wszystkie ćwiczenia w kolejności wykonywania, od rozgrzewki.
  final List<WorkoutStep> steps;

  List<Exercise> exercisesIn(WorkoutPhase phase) => [
    for (final step in steps)
      if (step.phase == phase) step.exercise,
  ];

  /// Numery kroków należących do tego samego bloku co krok [stepIndex].
  BlockRange blockAt(int stepIndex) {
    final phase = steps[stepIndex].phase;
    final offset = steps.indexWhere((step) => step.phase == phase);
    final block = exercisesIn(phase).blockAt(stepIndex - offset);
    return (start: block.start + offset, end: block.end + offset);
  }

  /// Liczba serii roboczych, czyli tych z zapisem wyniku.
  int get workingSets =>
      exercisesIn(WorkoutPhase.main)
          .fold(0, (sum, exercise) => sum + exercise.sets);

  /// Bez ćwiczeń głównych nie byłoby czego zapisać w historii.
  bool get canStart => steps.any((step) => step.recordsResults);

  /// Czy w części głównej jest ćwiczenie z masą ciała. Wtedy trening zaczyna
  /// się od wpisania masy ciała.
  bool get usesBodyweight =>
      steps.any((step) => step.recordsResults && step.exercise.usesBodyweight);

  /// Kopia ze zmianami; [day] podaje się jako funkcję, bo `null` też jest
  /// wartością.
  Workout copyWith({
    String? name,
    String? description,
    Weekday? Function()? day,
  }) => Workout(
    name: name ?? this.name,
    description: description ?? this.description,
    day: day == null ? this.day : day(),
    warmUp: exercisesIn(WorkoutPhase.warmUp),
    mainExercises: exercisesIn(WorkoutPhase.main),
  );

  /// Ten sam trening z inną listą ćwiczeń w jednej części.
  Workout withExercises(WorkoutPhase phase, List<Exercise> exercises) =>
      Workout(
        name: name,
        description: description,
        day: day,
        warmUp: phase == WorkoutPhase.warmUp
            ? exercises
            : exercisesIn(WorkoutPhase.warmUp),
        mainExercises: phase == WorkoutPhase.main
            ? exercises
            : exercisesIn(WorkoutPhase.main),
      );
}

/// Co plan przewiduje w danym tygodniu: trening albo test. [day] to dzień
/// treningu, a trening bez dnia ([isFlexible]) można zrobić do niedzieli.
typedef PlannedSession = ({String name, DateTime day, bool isFlexible});

/// Skąd pochodzi plan udostępniony przez trenera.
class PlanSource {
  const PlanSource({
    required this.originId,
    required this.sharedAt,
    this.author = '',
  });

  /// Identyfikator planu u trenera. Po nim kolejna wersja zastępuje
  /// poprzednią.
  final String originId;

  /// Kiedy trener utworzył kod; nowszy kod to nowsza wersja planu.
  final DateTime sharedAt;

  /// Podpis trenera, np. „Jan Kubasiak”; pusty, gdy się nie podpisał.
  final String author;
}

/// Plan treningowy, czyli zestaw jednostek dla jednej osoby lub celu.
class TrainingPlan {
  TrainingPlan({
    required this.id,
    required this.name,
    this.description = '',
    List<Workout> workouts = const [],
    this.source,
    this.assistantEnabled = true,
    List<TestDay> tests = const [],
  }) : workouts = List.unmodifiable(workouts),
       tests = List.unmodifiable(
         <TestDay>[...tests]
           ..sort((TestDay a, TestDay b) => a.date.compareTo(b.date)),
       ) {
    if (!_idPattern.hasMatch(id)) {
      throw ValidationException(
        tr(
          'Nieprawidłowy identyfikator planu „$id”.',
          'Invalid plan identifier “$id”.',
        ),
      );
    }
    if (name.trim().isEmpty) {
      throw ValidationException(
        tr('Plan musi mieć nazwę.', 'The plan must have a name.'),
      );
    }
  }

  /// Identyfikator jest też nazwą pliku, stąd ograniczony zestaw znaków.
  static final _idPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  final String id;
  final String name;
  final String description;
  final List<Workout> workouts;

  /// Trener, od którego pochodzi plan; `null` dla własnych planów.
  /// Planu od trenera nie edytuje się, ale można zrobić jego własną kopię.
  final PlanSource? source;

  bool get isFromTrainer => source != null;

  /// Czy asystent progresji podpowiada zmiany w treningach tego planu.
  /// Trener wyłącza go, gdy plan ma być wykonywany dokładnie tak, jak jest
  /// napisany, także u podopiecznych.
  final bool assistantEnabled;

  /// Daty testu, od najwcześniejszej. Taper przed testem nie zależy od
  /// [assistantEnabled]: trener wybiera go przy dacie.
  final List<TestDay> tests;

  /// Najbliższy test, który jeszcze się nie odbył.
  TestDay? nextTestAt(DateTime now) => nextTest(tests, now);

  /// Faza przygotowania do najbliższego testu w dniu [now].
  TaperPhase? taperPhaseAt(DateTime now) => nextTestAt(now)?.phaseAt(now);

  /// Oznaczenie treningu [workoutName] do wyników dla trenera; `null` dla
  /// własnego planu.
  AssignedWorkout? assign(String workoutName) => switch (source) {
    final source? => AssignedWorkout(
      planId: source.originId,
      planName: name,
      workoutName: workoutName,
      trainer: source.author,
    ),
    null => null,
  };

  /// Treningi i testy przewidziane w tygodniu [week].
  List<PlannedSession> sessionsIn(TrainingWeek week) => [
    for (final workout in workouts)
      if (workout.canStart)
        if (week.dateOf(workout.day ?? Weekday.sunday) case final day
            when !_isTestTime(day))
          (name: workout.name, day: day, isFlexible: workout.day == null),
    for (final test in tests)
      if (week.contains(test.date))
        (name: AssignedWorkout.testName, day: test.date, isFlexible: false),
  ];

  /// Czy dnia [day] zamiast treningu jest test albo odpoczynek przed nim
  /// i po nim, do końca tygodnia testu.
  bool _isTestTime(DateTime day) => tests.any(
    (test) => switch (test.phaseAt(day)) {
      TaperPhase.testDay || TaperPhase.finalDays => true,
      TaperPhase.taper => false,
      null =>
        day.isAfter(test.date) && TrainingWeek.of(day).contains(test.date),
    },
  );

  /// Ćwiczenie siłowe o nazwie [name] z treningów planu; `null`, gdy go nie
  /// ma.
  StrengthExercise? strengthExerciseNamed(String name) {
    final key = exerciseKey(name);
    for (final workout in workouts) {
      for (final step in workout.steps) {
        final exercise = step.exercise;
        if (step.recordsResults &&
            exercise is StrengthExercise &&
            exerciseKey(exercise.name) == key) {
          return exercise;
        }
      }
    }
    return null;
  }

  /// Plan z treningiem [index] po zmianach w kreatorze.
  ///
  /// Test wskazuje ćwiczenie nazwą. Gdy zmiana była zmianą nazwy, a starej
  /// nie ma już w żadnym treningu, testy przechodzą na nową nazwę.
  TrainingPlan withWorkout(int index, Workout changed) {
    final before = workouts[index].exercisesIn(WorkoutPhase.main);
    final after = changed.exercisesIn(WorkoutPhase.main);
    final updated = copyWith(workouts: [...workouts]..[index] = changed);
    if (before.length != after.length) return updated;
    Iterable<Exercise> missingIn(List<Exercise> all, List<Exercise> from) {
      final keys = {for (final exercise in all) exerciseKey(exercise.name)};
      return from.where((item) => !keys.contains(exerciseKey(item.name)));
    }

    final old = missingIn(after, before).toList();
    final fresh = missingIn(before, after).toList();
    if (old.length != 1 || fresh.length != 1) return updated;
    if (updated.strengthExerciseNamed(old.single.name) != null) return updated;
    return updated.copyWith(
      tests: [
        for (final test in tests)
          test.withRenamed(old.single.name, fresh.single.name),
      ],
    );
  }

  /// Kopia ze zmianami. Z nowym [id] powstaje osobny plan. [source] podaje
  /// się jako funkcję, bo `null` też jest wartością.
  ///
  /// Wszystkie kopie planu powstają tutaj, żeby nowe pole nie zginęło po
  /// drodze, np. przy dodawaniu planu z kodu.
  TrainingPlan copyWith({
    String? id,
    String? name,
    String? description,
    List<Workout>? workouts,
    bool? assistantEnabled,
    List<TestDay>? tests,
    PlanSource? Function()? source,
  }) => TrainingPlan(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    workouts: workouts ?? this.workouts,
    source: source == null ? this.source : source(),
    assistantEnabled: assistantEnabled ?? this.assistantEnabled,
    tests: tests ?? this.tests,
  );

  /// Własna kopia, którą można dowolnie zmieniać, także planu od trenera.
  TrainingPlan ownCopy({required String id, required String name}) =>
      copyWith(id: id, name: name, source: () => null);

  /// Plan otrzymany z kodu, z informacją o trenerze w [source].
  TrainingPlan receivedFrom(PlanSource source, {required String id}) =>
      copyWith(id: id, source: () => source);
}
