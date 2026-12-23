import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/plan_schedule.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/side_sets.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/week_change.dart';
import 'package:planer_treningow/domain/weekday.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_variant.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/session_screen.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/widgets/large_title_bar.dart';

import 'fakes.dart';

/// Środa, 23 grudnia 2026.
final _today = DateTime(2026, 12, 23, 12);

TrainingWeek _week(int offset) =>
    TrainingWeek.of(DateTime(2026, 12, 21 + 7 * offset));

StrengthExercise _squat({List<WeekChange> changes = const []}) =>
    StrengthExercise(
      name: 'Squat',
      reps: IntRange.exactly(5),
      sets: 5,
      tracksWeight: true,
      reserveTargets: const [2],
      changes: changes,
    );

Workout _workout(String name, {Weekday? day, List<WeekChange>? changes}) =>
    Workout(
      name: name,
      day: day,
      mainExercises: [_squat(changes: changes ?? const [])],
    );

/// Plan na 7 tygodni: akumulacja 4, deload 1, intensyfikacja 2.
TrainingPlan _plan({PlanSchedule? schedule, List<TestDay> tests = const []}) =>
    TrainingPlan(
      id: 'moj',
      name: 'Mój plan',
      schedule: schedule,
      fixedTests: tests,
      blocks: [
        PlanBlock(
          name: 'Akumulacja',
          weeks: 4,
          workouts: [
            _workout('A', day: Weekday.monday),
            _workout(
              'B',
              day: Weekday.wednesday,
              changes: [WeekChange(fromWeek: 3, sets: 4)],
            ),
          ],
        ),
        PlanBlock(
          name: 'Deload',
          weeks: 1,
          isDeload: true,
          workouts: [_workout('A', day: Weekday.monday)],
        ),
        PlanBlock(
          weeks: 2,
          workouts: [_workout('Ciężko', day: Weekday.friday)],
        ),
      ],
    );

CompletedWorkout _done(TrainingPlan plan, String name, DateTime at) =>
    CompletedWorkout(
      workoutName: name,
      startedAt: at,
      finishedAt: at.add(const Duration(hours: 1)),
      logs: [
        ExerciseLog(
          exerciseName: 'Squat',
          results: [SetResult(value: 5, measure: Measure.reps, weightKg: 100)],
        ),
      ],
      origin: plan.originOf(name, now: at),
    );

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

void main() {
  late FakePlanRepository plans;
  late FakeHistoryRepository history;

  setUp(() => history = FakeHistoryRepository());

  Future<void> openApp(
    WidgetTester tester,
    TrainingPlan plan, {
    Size screen = const Size(412, 1400),
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    plans = FakePlanRepository([plan]);
    await tester.pumpWidget(
      PlannerApp(
        plans: plans,
        samples: FakePlanRepository(),
        history: history,
        clients: FakeClientRepository(),
        settings: SettingsController(FakeSettingsRepository()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Test z dzisiejszą datą, żeby tydzień planu nie zależał od kalendarza.
  void onToday(String name, Future<void> Function(WidgetTester tester) body) =>
      testWidgets(
        name,
        (tester) => withClock(Clock.fixed(_today), () => body(tester)),
      );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text));

  Future<void> tapTooltip(WidgetTester tester, String text) =>
      tap(tester, find.byTooltip(text));

  Future<void> enter(WidgetTester tester, String label, String text) async {
    await tester.ensureVisible(_field(label));
    await tester.enterText(_field(label), text);
    await tester.pumpAndSettle();
  }

  Future<TrainingPlan> saved() async => (await plans.loadAll()).single;

  /// Zawartość zwykłych tekstów na ekranie, od góry.
  List<String> texts(WidgetTester tester, Pattern pattern) => [
    for (final element in find.textContaining(pattern).evaluate())
      (element.widget as Text).data ?? '',
  ];

  group('kreator', () {
    onToday('dzieli plan na tygodnie i potrafi to cofnąć', (tester) async {
      await openApp(
        tester,
        TrainingPlan(
          id: 'moj',
          name: 'Mój plan',
          workouts: [_workout('A', day: Weekday.monday)],
        ),
      );
      await tapTooltip(tester, 'Edytuj: Mój plan');
      await tapText(tester, 'Podziel na tygodnie');
      await enter(tester, 'Nazwa bloku (opcjonalnie)', 'Akumulacja');
      await tapTooltip(tester, 'Tydzień więcej');
      await tapTooltip(tester, 'Tydzień więcej');
      await tapTooltip(tester, 'Tydzień mniej');
      await tapText(tester, 'Podziel');

      var plan = await saved();
      expect(plan.weekCount, 5);
      expect(plan.blocks.single.name, 'Akumulacja');
      expect(plan.blocks.single.workouts.single.name, 'A');
      expect(find.text('Tygodnie 1–5'), findsOneWidget);
      expect(find.text('Akumulacja'), findsOneWidget);

      await tapText(tester, 'Usuń podział na tygodnie');
      plan = await saved();
      expect(plan.hasWeeks, isFalse);
      expect(plan.workouts.single.name, 'A');
      await tapText(tester, 'Cofnij');
      expect((await saved()).weekCount, 5);
    });

    onToday('dodaje deload i następny blok', (tester) async {
      await openApp(
        tester,
        TrainingPlan(
          id: 'moj',
          name: 'Mój plan',
          blocks: [
            PlanBlock(
              weeks: 4,
              workouts: [
                _workout('A', changes: [WeekChange(fromWeek: 3, sets: 4)]),
              ],
            ),
          ],
        ),
      );
      await tapTooltip(tester, 'Edytuj: Mój plan');
      await tapTooltip(tester, 'Dodaj deload');
      // Od razu otwiera deload, żeby go poprawić.
      expect(find.text('Tydzień 5'), findsOneWidget);
      expect(find.text('Deload'), findsOneWidget);
      await tap(tester, find.byType(CircleBackButton));

      final deload = (await saved()).blocks.last;
      expect(deload.isDeload, isTrue);
      expect(deload.weeks, 1);
      expect(
        deload.workouts.single.exercisesIn(WorkoutPhase.main).single.sets,
        2,
      );

      await tapTooltip(tester, 'Dodaj blok');
      // Po deloadzie trening wraca do tego, co było przed nim.
      expect(
        find.text('Zacznie się od kopii treningów z tygodnia 4.'),
        findsOneWidget,
      );
      await enter(tester, 'Nazwa bloku (opcjonalnie)', 'Intensyfikacja');
      await tapTooltip(tester, 'Tydzień mniej');
      await tapTooltip(tester, 'Tydzień mniej');
      await tapText(tester, 'Dodaj');
      expect(find.text('Tygodnie 6–7'), findsOneWidget);
      await tap(tester, find.byType(CircleBackButton));

      final plan = await saved();
      expect(plan.weekCount, 7);
      final squat = plan.blocks.last.workouts.single
          .exercisesIn(WorkoutPhase.main)
          .single;
      expect(squat.sets, 4);
      expect(squat.changes, isEmpty);
      expect(find.text('Blok 1'), findsOneWidget);
      expect(find.text('Intensyfikacja'), findsOneWidget);
    });

    onToday('zmienia blok i jego treningi', (tester) async {
      await openApp(tester, _plan());
      await tapTooltip(tester, 'Edytuj: Mój plan');
      await tapText(tester, 'Blok 3');
      expect(find.text('Tygodnie 6–7'), findsOneWidget);
      await tapTooltip(tester, 'Zmień blok');
      await enter(tester, 'Nazwa bloku (opcjonalnie)', 'Szczyt');
      await tapTooltip(tester, 'Tydzień więcej');
      await tapText(tester, 'Deload');
      await tapText(tester, 'Zapisz');
      expect(find.text('Szczyt'), findsOneWidget);
      expect(find.text('Tygodnie 6–8 · deload'), findsOneWidget);

      await tapTooltip(tester, 'Dodaj trening');
      await enter(tester, 'Nazwa', 'Lekko');
      await tapText(tester, 'Zapisz');
      final block = (await saved()).blocks.last;
      expect(block.weeks, 3);
      expect(block.isDeload, isTrue);
      expect(block.workouts.map((workout) => workout.name), [
        'Ciężko',
        'Lekko',
      ]);
      // Pozostałe bloki zostają nietknięte.
      expect((await saved()).blocks.first.workouts, hasLength(2));
    });

    onToday('bloki można powielić, przestawić i usunąć', (tester) async {
      await openApp(tester, _plan());
      await tapTooltip(tester, 'Edytuj: Mój plan');
      await tapTooltip(tester, 'Więcej: Akumulacja');
      await tapText(tester, 'Powiel');
      expect((await saved()).blocks.map((block) => block.name), [
        'Akumulacja',
        'Akumulacja (kopia)',
        'Deload',
        '',
      ]);
      expect((await saved()).weekCount, 11);
      expect(find.text('Tygodnie 5–8'), findsOneWidget);

      await tapTooltip(tester, 'Więcej: Akumulacja (kopia)');
      await tapText(tester, 'Usuń');
      expect((await saved()).weekCount, 7);
      await tapText(tester, 'Cofnij');
      expect((await saved()).weekCount, 11);
    });

    onToday('jedynego bloku nie da się usunąć', (tester) async {
      await openApp(
        tester,
        TrainingPlan(
          id: 'moj',
          name: 'Mój plan',
          blocks: [
            PlanBlock(weeks: 4, workouts: [_workout('A')]),
          ],
        ),
      );
      await tapTooltip(tester, 'Edytuj: Mój plan');
      await tapTooltip(tester, 'Więcej: Blok 1');
      await tapText(tester, 'Usuń');
      expect(
        find.text('Plan musi mieć co najmniej jeden blok.'),
        findsOneWidget,
      );
      expect((await saved()).blocks, hasLength(1));
    });

    group('zmiany w kolejnych tygodniach', () {
      Future<Exercise> squat() async => (await saved())
          .blocks
          .last
          .workouts
          .single
          .exercisesIn(WorkoutPhase.main)
          .single;

      /// Otwiera ćwiczenie z drugiego bloku, który zaczyna się w tygodniu 4.
      Future<void> openExercise(WidgetTester tester) async {
        await openApp(
          tester,
          TrainingPlan(
            id: 'moj',
            name: 'Mój plan',
            blocks: [
              PlanBlock(weeks: 3, workouts: [_workout('A')]),
              PlanBlock(weeks: 4, workouts: [_workout('B')]),
            ],
          ),
        );
        await tapTooltip(tester, 'Edytuj: Mój plan');
        await tapText(tester, 'Blok 2');
        await tapText(tester, 'B');
        await tapText(tester, 'Część główna (1)');
        await tapText(tester, 'Squat');
      }

      final dialog = find.byType(AlertDialog);

      Future<void> write(WidgetTester tester, String label, String text) =>
          tester.enterText(
            find.descendant(of: dialog, matching: _field(label)),
            text,
          );

      Future<void> saveChange(WidgetTester tester) async {
        await tester.tap(
          find.descendant(of: dialog, matching: find.text('Zapisz')),
        );
        await tester.pumpAndSettle();
      }

      onToday('mają numery tygodni całego planu', (tester) async {
        await openExercise(tester);
        await tapText(tester, 'Dodaj zmianę');
        await tapTooltip(tester, 'Tydzień później');
        await write(tester, 'Serie', '3');
        await write(tester, 'RIR', '4-3-3');
        await saveChange(tester);
        expect(dialog, findsNothing);
        expect(find.text('Od tygodnia 6'), findsOneWidget);
        expect(find.text('3 serie, RIR 4-3-3'), findsOneWidget);

        await tapText(tester, 'Zapisz');
        final exercise = await squat();
        expect(exercise.changes.single.fromWeek, 3);
        expect(exercise.inWeek(2).sets, 5);
        expect(exercise.inWeek(3).sets, 3);
        expect(exercise.inWeek(3).reserveTargets, [4, 3, 3]);
        expect(
          find.textContaining('od\u00A0tyg.\u00A06: 3 serie, RIR 4-3-3'),
          findsOneWidget,
        );

        // Zmianę można poprawić i usunąć.
        await tapText(tester, 'Squat');
        await tapText(tester, 'Od tygodnia 6');
        await write(tester, 'Powtórzenia', '4');
        await saveChange(tester);
        expect(find.text('3 serie, 4 powt., RIR 4-3-3'), findsOneWidget);
        await tapTooltip(tester, 'Usuń zmianę');
        await tapText(tester, 'Zapisz');
        expect((await squat()).changes, isEmpty);
      });

      onToday('mogą dołożyć serię tylko jednej stronie', (tester) async {
        await openExercise(tester);
        await tapText(tester, 'Osobno na każdą stronę');
        await tapText(tester, 'Różna liczba serii na stronę');
        await enter(tester, 'Serie: lewa', '2');
        await enter(tester, 'Serie: prawa', '2');
        await tapText(tester, 'Dodaj zmianę');
        await write(tester, 'Serie: prawa', '3');
        await saveChange(tester);
        expect(find.text('serie P: 3, L: 2'), findsOneWidget);
        // Kolejna zmiana lewej zostawia prawej to, co miała od tygodnia 5.
        await tapText(tester, 'Dodaj zmianę');
        await write(tester, 'Serie: lewa', '3');
        await saveChange(tester);
        expect(find.text('3 serie'), findsOneWidget);

        await tapText(tester, 'Zapisz');
        final exercise = await squat();
        expect(exercise.sideSets, isNull);
        expect(exercise.sets, 2);
        expect(exercise.inWeek(2).sideSets, SideSets(left: 2, right: 3));
        expect(exercise.inWeek(3).sideSets, isNull);
        expect(exercise.inWeek(3).sets, 3);

        // Bez podziału na strony zmiana dotyczy całego ćwiczenia.
        await tapText(tester, 'Squat');
        expect(_field('Serie: lewa'), findsOneWidget);
        await tapText(tester, 'Osobno na każdą stronę');
        await tapText(tester, 'Zapisz');
        final both = await squat();
        expect(both.inWeek(2).sets, 3);
        expect(both.inWeek(2).sideSets, isNull);
      });

      onToday('nie pozwalają na niemożliwe serie i RIR', (tester) async {
        await openExercise(tester);
        await tapText(tester, 'Dodaj zmianę');
        await saveChange(tester);
        expect(
          find.text('Zmiana tygodnia niczego nie zmienia.'),
          findsOneWidget,
        );
        await write(tester, 'Serie', '4');
        await write(tester, 'RIR', '3-2');
        await saveChange(tester);
        expect(
          find.text('Squat: podano 2 wartości RIR/SIR na 4 serii.'),
          findsOneWidget,
        );
        await write(tester, 'RIR', 'x');
        await saveChange(tester);
        expect(find.textContaining('Nie rozumiem RIR/SIR'), findsOneWidget);
        // Myślnik usuwa RIR, a puste pole zostawia dotychczasowy.
        await write(tester, 'RIR', '-');
        await saveChange(tester);
        expect(find.text('4 serie, bez RIR'), findsOneWidget);

        // Druga zmiana dostaje następny tydzień; ten sam jest zajęty.
        await tapText(tester, 'Dodaj zmianę');
        await tapTooltip(tester, 'Tydzień wcześniej');
        await write(tester, 'Serie', '3');
        await saveChange(tester);
        expect(
          find.text('Squat: dwie zmiany od tego samego tygodnia.'),
          findsOneWidget,
        );
        await tapTooltip(tester, 'Tydzień później');
        await saveChange(tester);
        expect(find.text('Od tygodnia 5'), findsOneWidget);
        expect(find.text('Od tygodnia 6'), findsOneWidget);
      });

      onToday('zmiana rodzaju ćwiczenia zostawia tylko pasujące pola', (
        tester,
      ) async {
        await openExercise(tester);
        await tapText(tester, 'Dodaj zmianę');
        await write(tester, 'Serie', '4');
        await saveChange(tester);
        await tapText(tester, 'Dodaj zmianę');
        await write(tester, 'Powtórzenia', '3');
        await saveChange(tester);
        expect(find.text('3 powt.'), findsOneWidget);

        await tapText(tester, 'Czas');
        expect(find.text('3 powt.'), findsNothing);
        expect(find.text('4 serie'), findsOneWidget);
        await enter(tester, 'Czas serii', '20 s');
        await tapText(tester, 'Dodaj zmianę');
        await write(tester, 'Czas serii', '30 s');
        await saveChange(tester);
        await tapText(tester, 'Zapisz');
        final plank = await squat();
        expect(plank.inWeek(2).goal, '20 s');
        expect(plank.inWeek(2).sets, 4);
        expect(plank.inWeek(3).goal, '30 s');
      });

      onToday('nie ma ich w planie bez tygodni', (tester) async {
        await openApp(
          tester,
          TrainingPlan(id: 'moj', name: 'Mój plan', workouts: [_workout('A')]),
        );
        await tapTooltip(tester, 'Edytuj: Mój plan');
        await tapText(tester, 'A');
        await tapText(tester, 'Część główna (1)');
        await tapText(tester, 'Squat');
        expect(find.text('Skok ciężaru (kg)'), findsOneWidget);
        expect(find.text('Zmiany w kolejnych tygodniach'), findsNothing);
      });
    });

    onToday('test ma tydzień planu albo stałą datę', (tester) async {
      await openApp(tester, _plan(schedule: PlanSchedule(start: _week(0))));
      await tapTooltip(tester, 'Edytuj: Mój plan');
      await tapText(tester, 'Dodaj datę testu');
      // Domyślnie ostatni tydzień: 1–7 lutego 2027.
      expect(find.textContaining('Blok 3 · 5 lut 2027'), findsOneWidget);
      await tapTooltip(tester, 'Tydzień wcześniej');
      await tapText(tester, 'So');
      await tapText(tester, 'Squat');
      await tapText(tester, 'Zapisz');
      expect(find.text('Tydzień 6, sobota · taper 7 dni'), findsOneWidget);
      var plan = await saved();
      expect(plan.blocks.last.tests.single.week, 1);
      expect(plan.tests.single.date, DateTime(2027, 1, 30));

      await tapText(tester, 'Tydzień 6, sobota · taper 7 dni');
      await tapText(tester, 'Stała data');
      await tapText(tester, 'Zapisz');
      plan = await saved();
      expect(plan.blocks.last.tests, isEmpty);
      expect(plan.fixedTests, hasLength(1));

      await tap(tester, find.byIcon(Icons.delete_outline_rounded));
      expect((await saved()).fixedTests, isEmpty);
    });
  });

  group('lista treningów', () {
    onToday('pyta o początek i zapamiętuje wybór', (tester) async {
      await openApp(tester, _plan());
      expect(find.text('Kiedy zaczynasz?'), findsOneWidget);
      expect(find.textContaining('7 tygodni'), findsOneWidget);
      await tapText(tester, 'Wybierz początek');
      await tapText(tester, 'Następny poniedziałek, 28 gru');
      expect((await saved()).schedule, PlanSchedule(start: _week(1)));
      expect(find.text('Start 28 gru'), findsOneWidget);
      expect(find.textContaining('za 5 dni'), findsOneWidget);

      await tapTooltip(tester, 'Więcej: Mój plan');
      await tapText(tester, 'Zmień początek planu');
      await tapText(tester, 'Ten poniedziałek, 21 gru');
      expect(find.text('Tydzień 1 z 7'), findsOneWidget);
      expect(find.text('Akumulacja · 21–27 gru'), findsOneWidget);
    });

    onToday('dawniejszy początek nie pyta o minione tygodnie', (tester) async {
      await openApp(tester, _plan());
      await tapText(tester, 'Wybierz początek');
      await tapText(tester, 'Inny dzień, także dawniejszy');
      // Do wyboru są tylko poniedziałki.
      await tapText(tester, '15');
      await tapText(tester, '7');
      await tapText(tester, 'OK');
      expect(find.text('Tydzień 3 z 7'), findsOneWidget);
      expect(find.textContaining('bez treningu'), findsNothing);
    });

    onToday('pierwszy trening sam zaczyna plan', (tester) async {
      final plan = _plan();
      await openApp(tester, plan);
      await history.add(_done(plan, 'A', _today));
      await tester.pumpAndSettle();
      expect((await saved()).schedule, PlanSchedule(start: _week(0)));
      expect(find.text('Tydzień 1 z 7'), findsOneWidget);
      expect(find.text('Zrobiony 23 gru'), findsOneWidget);
    });

    onToday('dzisiejszy trening stoi na górze, zrobiony ma znacznik', (
      tester,
    ) async {
      final plan = _plan(schedule: PlanSchedule(start: _week(0)));
      history.saved.add(_done(plan, 'A', DateTime(2026, 12, 21, 18)));
      await openApp(tester, plan);
      expect(find.text('Dziś'), findsOneWidget);
      expect(find.text('Zrobiony 21 gru'), findsOneWidget);
      expect(texts(tester, RegExp(r'^[AB]$')), ['B', 'A']);
    });

    onToday('trening ma postać z bieżącego tygodnia', (tester) async {
      final plan = _plan().startingIn(_week(-2), now: _today);
      await openApp(tester, plan);
      expect(find.text('Tydzień 3 z 7'), findsOneWidget);
      await tapText(tester, 'B');
      expect(find.text('Tydzień 3 z 7 · Akumulacja'), findsOneWidget);
      expect(find.text(keepUnits('4 × 5 powt.')), findsOneWidget);
    });

    onToday('w deloadzie mówi, że trening jest celowo lżejszy', (tester) async {
      final plan = _plan().startingIn(_week(-4), now: _today);
      await openApp(tester, plan);
      expect(find.text('Tydzień 5 z 7'), findsOneWidget);
      await tapText(tester, 'A');
      expect(find.text('Deload z planu'), findsOneWidget);
      await tapText(tester, 'Rozpocznij trening');
      final session = tester
          .widget<SessionScreen>(find.byType(SessionScreen))
          .session;
      expect(session.workout.name, 'A · deload');
      expect(session.variant, WorkoutVariant.deload);
      expect(session.origin?.week, 5);
    });

    group('po opuszczonym tygodniu', () {
      Future<void> openMissed(
        WidgetTester tester, {
        List<TestDay> tests = const [],
      }) {
        final plan = _plan(
          schedule: PlanSchedule(start: _week(-2)),
          tests: tests,
        );
        history.saved.add(_done(plan, 'A', DateTime(2026, 12, 7, 18)));
        return openApp(tester, plan);
      }

      onToday('można go powtórzyć', (tester) async {
        await openMissed(tester);
        expect(find.text('Tydzień 2 bez treningu'), findsOneWidget);
        expect(
          find.textContaining('przesunie się wtedy o 1 tydzień'),
          findsOneWidget,
        );
        expect(find.textContaining('stałą datą'), findsNothing);
        await tapText(tester, 'Powtórz tydzień 2');
        expect(find.text('Tydzień 2 z 7'), findsOneWidget);
        expect((await saved()).schedule!.repeated, {_week(-1)});
      });

      onToday('można iść dalej', (tester) async {
        await openMissed(
          tester,
          tests: [
            TestDay(
              date: DateTime(2027, 2, 20),
              exercises: [
                TestedExercise(name: 'Squat', kind: TestKind.oneRepMax),
              ],
            ),
          ],
        );
        expect(
          find.textContaining('Testy ze stałą datą się nie przesuną.'),
          findsOneWidget,
        );
        await tapText(tester, 'Przejdź do tygodnia 3');
        expect(find.text('Tydzień 3 z 7'), findsOneWidget);
        expect((await saved()).schedule!.passed, {_week(-1)});
      });

      onToday('bez historii o nic nie pyta', (tester) async {
        final plan = _plan(schedule: PlanSchedule(start: _week(-2)));
        history = _BrokenHistory();
        await openApp(tester, plan);
        expect(find.text('Tydzień 3 z 7'), findsOneWidget);
        expect(find.textContaining('bez treningu'), findsNothing);
      });
    });

    onToday('ukończony plan można zacząć od nowa', (tester) async {
      await openApp(tester, _plan().startingIn(_week(-7), now: _today));
      expect(find.text('Plan ukończony'), findsOneWidget);
      expect(find.textContaining('2 lis – 20 gru'), findsOneWidget);
      // Zostają treningi z ostatniego tygodnia.
      expect(find.text('Ciężko'), findsOneWidget);
      await tapText(tester, 'Zacznij od nowa');
      await tapText(tester, 'Ten poniedziałek, 21 gru');
      expect(find.text('Tydzień 1 z 7'), findsOneWidget);
    });

    onToday('koniec planu z opuszczonym tygodniem też wymaga decyzji', (
      tester,
    ) async {
      final plan = _plan(schedule: PlanSchedule(start: _week(-7)));
      history.saved.add(_done(plan, 'Ciężko', DateTime(2026, 12, 11, 18)));
      await openApp(tester, plan);
      expect(find.text('Tydzień 7 bez treningu'), findsOneWidget);
      await tapText(tester, 'Zakończ plan');
      expect(find.text('Plan ukończony'), findsOneWidget);
    });
  });
}

/// Historia, której nie da się odczytać.
class _BrokenHistory extends FakeHistoryRepository {
  @override
  Future<List<CompletedWorkout>> loadAll() => Future.error(Exception('dysk'));
}
