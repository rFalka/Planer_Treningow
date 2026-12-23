import 'completed_workout.dart';
import 'errors.dart';
import 'exercise.dart';
import 'identifier.dart';
import 'language.dart';
import 'plan_block.dart';
import 'plan_schedule.dart';
import 'strength_test.dart';
import 'training_week.dart';
import 'weekday.dart';
import 'workout.dart';
import 'workout_origin.dart';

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

  /// Identyfikator planu w aplikacji trenera. Po nim rozpoznaje się nowszą
  /// wersję tego samego planu.
  final String originId;

  /// Kiedy trener wysłał tę wersję.
  final DateTime sharedAt;

  /// Podpis trenera; pusty, gdy się nie podpisał.
  final String author;
}

/// Na jakim etapie jest plan podzielony na tygodnie.
enum PlanStage {
  /// Plan bez tygodni, bez początku i końca.
  open,

  /// Ćwiczący nie wybrał jeszcze początku.
  unscheduled,

  /// Pierwszy tydzień dopiero będzie.
  upcoming,
  running,
  finished,
}

/// Plan treningowy, czyli zestaw jednostek dla jednej osoby lub celu.
///
/// Składa się z bloków po kilka tygodni. Plan bez podziału na tygodnie to
/// jeden blok bez końca, więc reszta aplikacji nie musi rozróżniać obu
/// rodzajów: pyta o treningi na dziś ([workoutsAt]).
class TrainingPlan {
  TrainingPlan({
    required this.id,
    required this.name,
    this.description = '',
    List<Workout> workouts = const [],
    List<PlanBlock>? blocks,
    this.source,
    this.assistantEnabled = true,
    List<TestDay> fixedTests = const [],
    this.schedule,
  }) : blocks = List.unmodifiable(blocks ?? [PlanBlock(workouts: workouts)]),
       fixedTests = List.unmodifiable(
         <TestDay>[...fixedTests]
           ..sort((TestDay a, TestDay b) => a.date.compareTo(b.date)),
       ) {
    if (!isIdentifier(id)) {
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
    if (this.blocks.isEmpty) {
      throw ValidationException(
        tr('Plan musi mieć blok.', 'The plan must have a block.'),
      );
    }
    if (this.blocks.length > 1 &&
        this.blocks.any((block) => block.weeks == null)) {
      throw ValidationException(
        tr(
          'W planie z kilkoma blokami każdy musi mieć liczbę tygodni.',
          'In a plan with several blocks each one needs its number of weeks.',
        ),
      );
    }
  }

  final String id;
  final String name;
  final String description;

  /// Bloki po kolei, co najmniej jeden.
  final List<PlanBlock> blocks;

  /// Trener, od którego przyszedł plan; `null` dla planów własnych
  /// i przykładowych.
  final PlanSource? source;

  /// Plan od trenera zmienia tylko trener, przysyłając nową wersję.
  bool get isFromTrainer => source != null;

  /// Czy asystent progresji podpowiada zmiany w treningach tego planu.
  /// Trener wyłącza go, gdy plan ma być wykonywany dokładnie tak, jak jest
  /// napisany, także u podopiecznych.
  final bool assistantEnabled;

  /// Testy ze stałą datą, np. zawody, od najwcześniejszego. Nie przesuwają
  /// się z planem.
  final List<TestDay> fixedTests;

  /// Kiedy ćwiczący robi kolejne tygodnie; `null`, dopóki nie wybierze
  /// początku. Trener go nie wysyła, bo każdy zaczyna kiedy indziej.
  final PlanSchedule? schedule;

  /// Czy plan jest podzielony na tygodnie.
  bool get hasWeeks => blocks.first.weeks != null;

  /// Długość planu w tygodniach; 0 w planie bez podziału.
  int get weekCount => blocks.fold(0, (sum, block) => sum + (block.weeks ?? 0));

  /// Treningi ze wszystkich bloków, w postaci z kreatora.
  List<Workout> get workouts => [for (final block in blocks) ...block.workouts];

  /// Numer w planie, od którego zaczyna się blok [index].
  int firstWeekOf(int index) =>
      1 + blocks.take(index).fold(0, (sum, block) => sum + (block.weeks ?? 0));

  /// Tygodnie bloku [index]; `null` w planie bez podziału na tygodnie.
  BlockWeeks? weeksOf(int index) => switch (blocks[index].weeks) {
    final weeks? => (first: firstWeekOf(index), count: weeks),
    null => null,
  };

  /// Nazwa bloku [index], a bez niej jego numer, np. „Blok 2”.
  String blockName(int index) => blocks[index].name.isEmpty
      ? tr('Blok ${index + 1}', 'Block ${index + 1}')
      : blocks[index].name;

  /// Tygodnie bloku [index] w słowach, np. „Tygodnie 1–4”.
  String weeksLabel(int index) => switch (weeksOf(index)) {
    (:final first, count: 1) => tr('Tydzień $first', 'Week $first'),
    (:final first, :final count) => tr(
      'Tygodnie $first–${first + count - 1}',
      'Weeks $first–${first + count - 1}',
    ),
    null => '',
  };

  /// Blok, na którym opiera się nowy: ostatni, który nie jest deloadem. Po
  /// deloadzie trening wraca do tego, co było przed nim.
  int get baseBlockIndex {
    final index = blocks.lastIndexWhere((block) => !block.isDeload);
    return index < 0 ? blocks.length - 1 : index;
  }

  /// Tydzień planu [number], a poza planem najbliższy; `null` w planie bez
  /// podziału na tygodnie.
  PlanWeek? weekNumbered(int number) {
    if (!hasWeeks) return null;
    final wanted = number.clamp(1, weekCount);
    for (final (index, block) in blocks.indexed) {
      final weekInBlock = wanted - firstWeekOf(index) + 1;
      if (weekInBlock <= block.weeks!) {
        return PlanWeek(
          number: wanted,
          block: block,
          blockIndex: index,
          weekInBlock: weekInBlock,
        );
      }
    }
    return null;
  }

  /// Tydzień planu w tygodniu kalendarza [week]; `null` poza planem i bez
  /// wybranego początku.
  PlanWeek? weekIn(TrainingWeek week) {
    final number = schedule?.numberIn(week);
    return number == null || number < 1 || number > weekCount
        ? null
        : weekNumbered(number);
  }

  PlanStage stageAt(DateTime now) {
    if (!hasWeeks) return PlanStage.open;
    final number = schedule?.numberIn(TrainingWeek.of(now));
    if (number == null) return PlanStage.unscheduled;
    if (number < 1) return PlanStage.upcoming;
    return number > weekCount ? PlanStage.finished : PlanStage.running;
  }

  /// Tydzień, który dziś się pokazuje: bieżący, przed startem pierwszy, a po
  /// zakończeniu planu ostatni. `null` w planie bez podziału na tygodnie.
  PlanWeek? weekAt(DateTime now) =>
      weekNumbered(schedule?.numberIn(TrainingWeek.of(now)) ?? 1);

  /// Treningi w postaci na dziś.
  List<Workout> workoutsAt(DateTime now) =>
      weekAt(now)?.workouts ?? blocks.first.workouts;

  /// Testy z datami, od najwcześniejszego. Test z tygodnia planu ma datę
  /// dopiero po wybraniu początku.
  ///
  /// Taper przed testem nie zależy od [assistantEnabled]: trener wybiera go
  /// przy teście.
  List<TestDay> get tests => [
    ...fixedTests,
    if (schedule case final schedule?)
      for (final (index, block) in blocks.indexed)
        for (final test in block.tests)
          test.on(
            schedule
                .weekOf(firstWeekOf(index) - 1 + _weekWithin(block, test))
                .dateOf(test.day),
          ),
  ]..sort((a, b) => a.date.compareTo(b.date));

  /// Po skróceniu bloku test z usuniętego tygodnia zostaje w ostatnim.
  static int _weekWithin(PlanBlock block, BlockTest test) =>
      test.week.clamp(1, block.weeks ?? test.week);

  /// Najbliższy test, który jeszcze się nie odbył.
  TestDay? nextTestAt(DateTime now) => nextTest(tests, now);

  /// Faza przygotowania do najbliższego testu w dniu [now].
  TaperPhase? taperPhaseAt(DateTime now) => nextTestAt(now)?.phaseAt(now);

  /// Identyfikator, pod którym historia pamięta ten plan.
  String get originId => source?.originId ?? id;

  /// Czy [workout] był treningiem z tego planu.
  bool isSourceOf(CompletedWorkout workout) =>
      workout.origin?.planId == originId;

  /// Oznaczenie wyniku treningu [workoutName] zaczętego w chwili [now].
  WorkoutOrigin originOf(String workoutName, {DateTime? now}) => WorkoutOrigin(
    planId: originId,
    planName: name,
    workoutName: workoutName,
    trainer: source?.author,
    week: now == null ? null : weekAt(now)?.number,
  );

  /// Treningi i testy przewidziane w tygodniu [week].
  List<PlannedSession> sessionsIn(TrainingWeek week) {
    final dated = tests;
    return [
      for (final workout
          in hasWeeks
              ? weekIn(week)?.workouts ?? const <Workout>[]
              : blocks.single.workouts)
        if (workout.canStart)
          if (week.dateOf(workout.day ?? Weekday.sunday) case final day
              when !_isTestTime(day, dated))
            (name: workout.name, day: day, isFlexible: workout.day == null),
      for (final test in dated)
        if (week.contains(test.date))
          (name: WorkoutOrigin.testName, day: test.date, isFlexible: false),
    ];
  }

  /// Czy dnia [day] zamiast treningu jest test albo odpoczynek przed nim
  /// i po nim, do końca tygodnia testu.
  static bool _isTestTime(DateTime day, List<TestDay> tests) => tests.any(
    (test) => switch (test.phaseAt(day)) {
      TaperPhase.testDay || TaperPhase.finalDays => true,
      TaperPhase.taper => false,
      null =>
        day.isAfter(test.date) && TrainingWeek.of(day).contains(test.date),
    },
  );

  /// Ćwiczenie o nazwie [name], z którego da się zrobić test; `null`, gdy go
  /// nie ma. Zwykłe serie mają pierwszeństwo przed techniką specjalistyczną.
  Exercise? testableNamed(String name) {
    final key = exerciseKey(name);
    final found = [
      for (final workout in workouts)
        for (final step in workout.steps)
          if (step.recordsResults &&
              step.exercise.isTestable &&
              exerciseKey(step.exercise.name) == key)
            step.exercise,
    ];
    return found.whereType<StrengthExercise>().firstOrNull ?? found.firstOrNull;
  }

  /// Plan z blokiem [index] po zmianach w kreatorze.
  TrainingPlan withBlock(int index, PlanBlock block) =>
      copyWith(blocks: [...blocks]..[index] = block);

  /// Plan bez podziału na tygodnie, z treningami z pierwszego tygodnia.
  /// Początek i testy z tygodni planu przestają mieć sens, więc znikają.
  TrainingPlan withoutWeeks() => copyWith(
    blocks: [PlanBlock(workouts: blocks.first.workoutsIn(1))],
    schedule: () => null,
  );

  /// Plan z treningiem [index] z bloku [blockIndex] po zmianach w kreatorze.
  ///
  /// Test wskazuje ćwiczenie nazwą. Gdy zmiana była zmianą nazwy, a starej
  /// nie ma już w żadnym treningu, testy przechodzą na nową nazwę.
  TrainingPlan withWorkout(int blockIndex, int index, Workout changed) {
    final block = blocks[blockIndex];
    final before = block.workouts[index].exercisesIn(WorkoutPhase.main);
    final after = changed.exercisesIn(WorkoutPhase.main);
    final updated = withBlock(
      blockIndex,
      block.copyWith(workouts: [...block.workouts]..[index] = changed),
    );
    if (before.length != after.length) return updated;
    Iterable<Exercise> missingIn(List<Exercise> all, List<Exercise> from) {
      final keys = {for (final exercise in all) exerciseKey(exercise.name)};
      return from.where((item) => !keys.contains(exerciseKey(item.name)));
    }

    final old = missingIn(after, before).toList();
    final fresh = missingIn(before, after).toList();
    if (old.length != 1 || fresh.length != 1) return updated;
    final (from, to) = (old.single.name, fresh.single.name);
    if (updated.testableNamed(from) != null) return updated;
    return updated.copyWith(
      fixedTests: [for (final test in fixedTests) test.withRenamed(from, to)],
      blocks: [
        for (final block in updated.blocks)
          block.copyWith(
            tests: [for (final test in block.tests) test.withRenamed(from, to)],
          ),
      ],
    );
  }

  /// Kopia ze zmianami. Z nowym [id] powstaje osobny plan. [source]
  /// i [schedule] podaje się jako funkcje, bo `null` też jest wartością.
  ///
  /// Wszystkie kopie planu powstają tutaj, żeby nowe pole nie zginęło po
  /// drodze, np. przy dodawaniu planu z kodu.
  TrainingPlan copyWith({
    String? id,
    String? name,
    String? description,
    List<PlanBlock>? blocks,
    bool? assistantEnabled,
    List<TestDay>? fixedTests,
    PlanSource? Function()? source,
    PlanSchedule? Function()? schedule,
  }) => TrainingPlan(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    blocks: blocks ?? this.blocks,
    source: source == null ? this.source : source(),
    assistantEnabled: assistantEnabled ?? this.assistantEnabled,
    fixedTests: fixedTests ?? this.fixedTests,
    schedule: schedule == null ? this.schedule : schedule(),
  );

  /// Ten sam plan z początkiem w tygodniu [week], gdy dziś jest [now].
  ///
  /// Kto podaje dawniejszy początek, ćwiczył już według tego planu, np.
  /// z kartki, więc o minione tygodnie aplikacja nie pyta.
  TrainingPlan startingIn(TrainingWeek week, {required DateTime now}) {
    final current = TrainingWeek.of(now);
    return copyWith(
      schedule: () => PlanSchedule(
        start: week,
        passed: [
          for (var past = week; past.isBefore(current); past = past.next) past,
        ],
      ),
    );
  }

  /// Ten sam plan, a jeśli ćwiczący nie wybrał początku i zrobił w tym
  /// tygodniu pierwszy trening, to z początkiem w tym tygodniu.
  TrainingPlan startedBy(Iterable<CompletedWorkout> history, DateTime now) {
    if (stageAt(now) != PlanStage.unscheduled) return this;
    final week = TrainingWeek.of(now);
    // Wynik bez numeru tygodnia pochodzi sprzed podziału planu na tygodnie.
    final isStarted = history.any(
      (workout) =>
          isSourceOf(workout) &&
          workout.origin?.week != null &&
          week.contains(workout.startedAt),
    );
    return isStarted ? startingIn(week, now: now) : this;
  }

  /// Własna kopia, którą można dowolnie zmieniać, także planu od trenera.
  /// Początku nie ma, bo kopię zaczyna się od nowa.
  TrainingPlan ownCopy({required String id, required String name}) =>
      copyWith(id: id, name: name, source: () => null, schedule: () => null);

  /// Plan otrzymany z kodu, z informacją o trenerze w [source] i z początkiem
  /// [schedule] z poprzedniej wersji.
  TrainingPlan receivedFrom(
    PlanSource source, {
    required String id,
    PlanSchedule? schedule,
  }) => copyWith(id: id, source: () => source, schedule: () => schedule);
}
