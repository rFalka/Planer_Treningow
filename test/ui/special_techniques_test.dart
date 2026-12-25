import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/set_pattern/set_pattern.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/progress.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/split_set_result.dart';
import 'package:planer_treningow/domain/technique/technique.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/week_change.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/exercise_progress_screen.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/session_screen.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';
import 'package:planer_treningow/ui/widgets/rest_view.dart';
import 'package:planer_treningow/ui/workout_preview_screen.dart';

import 'fakes.dart';

const _halfMinute = Duration(seconds: 30);
const _phone = Size(412, 892);

final _cluster = Cluster(reps: const [2, 2, 2], pause: _halfMinute);

SpecialExercise _exercise(
  Technique technique, {
  String name = 'Bench',
  int sets = 2,
  Duration rest = Duration.zero,
  bool tracksWeight = true,
  bool usesBodyweight = false,
  bool perSide = false,
  List<int> reserve = const [],
  RampUp? rampUp,
  List<WeekChange> changes = const [],
}) => SpecialExercise(
  name: name,
  technique: technique,
  sets: sets,
  rest: rest,
  tracksWeight: tracksWeight,
  usesBodyweight: usesBodyweight,
  perSide: perSide,
  reserveTargets: reserve,
  rampUp: rampUp,
  changes: changes,
);

CompletedWorkout _done(int day, Exercise planned, List<SetResult> results) =>
    CompletedWorkout(
      workoutName: 'W',
      startedAt: DateTime(2026, 12, day, 12),
      finishedAt: DateTime(2026, 12, day, 13),
      logs: [
        ExerciseLog(
          exerciseName: planned.name,
          exercise: planned,
          results: results,
        ),
      ],
    );

SetResult _reps(int reps, {double? kg}) =>
    SetResult(measure: Measure.reps, value: reps, weightKg: kg);

void _usePhone(WidgetTester tester, [Size size = _phone]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('kreator', () {
    late FakePlanRepository plans;

    Finder field(String label) => find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == label,
    );

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> enter(WidgetTester tester, String label, String text) async {
      await tester.ensureVisible(field(label));
      await tester.enterText(field(label), text);
      await tester.pumpAndSettle();
    }

    String textIn(WidgetTester tester, String label) =>
        tester.widget<TextField>(field(label)).controller!.text;

    /// Otwiera część główną treningu z ćwiczeniami [exercises].
    Future<void> open(
      WidgetTester tester,
      List<Exercise> exercises, {
      int weeks = 0,
      Size size = _phone,
    }) async {
      _usePhone(tester, size);
      final workout = Workout(name: 'A', mainExercises: exercises);
      plans = FakePlanRepository([
        TrainingPlan(
          id: 'moj',
          name: 'Mój plan',
          workouts: [workout],
          blocks: weeks == 0
              ? null
              : [
                  PlanBlock(weeks: weeks, workouts: [workout]),
                ],
        ),
      ]);
      await tester.pumpWidget(
        PlannerApp(
          plans: plans,
          samples: FakePlanRepository(),
          history: FakeHistoryRepository(),
          clients: FakeClientRepository(),
          settings: SettingsController(FakeSettingsRepository()),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Edytuj: Mój plan'));
      if (weeks > 0) await tap(tester, find.textContaining('Blok 1'));
      await tap(tester, find.text('A'));
      await tap(tester, find.text('Część główna (${exercises.length})'));
    }

    Future<List<Exercise>> saved() async => (await plans.loadAll())
        .single
        .workouts
        .single
        .exercisesIn(WorkoutPhase.main);

    testWidgets('przyciski stoją tak, jak chciał autor', (tester) async {
      await open(tester, [_exercise(_cluster)]);
      final superset = tester.getCenter(find.text('Superseria'));
      final special = tester.getCenter(find.text('Specjalistyczne'));
      final add = tester.getCenter(find.text('Ćwiczenie'));
      expect(superset.dy, special.dy);
      expect(superset.dx, lessThan(special.dx));
      expect(add.dy, greaterThan(special.dy));
      expect(add.dx, greaterThan(_phone.width / 2));
    });

    testWidgets('w rozgrzewce nie ma technik', (tester) async {
      await open(tester, const []);
      await tap(tester, find.text('Rozgrzewka (0)'));
      expect(find.text('Specjalistyczne'), findsNothing);
    });

    testWidgets('klaster dodaje się z menu, z gotowymi liczbami', (
      tester,
    ) async {
      await open(tester, const [], size: const Size(320, 640));
      await tap(tester, find.text('Specjalistyczne'));
      for (final name in [
        'Klaster',
        'Top set + back-off',
        'Rest-pause / myo-reps',
        'Drop set',
        'Powtórzenia na czas',
        'AMRAP na czas',
        'EMOM',
      ]) {
        await tester.scrollUntilVisible(
          find.text(name),
          100,
          scrollable: find.byType(Scrollable).last,
        );
      }
      await tester.scrollUntilVisible(
        find.text('Klaster'),
        -100,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(tester, find.text('Klaster'));
      expect(find.text(_cluster.rules), findsOneWidget);
      await enter(tester, 'Nazwa ćwiczenia', 'Wyciskanie');
      await enter(tester, 'Mini-serie', '3-2-1');
      await enter(tester, 'Krótka przerwa (s)', '20');
      await tap(tester, find.text('Zapisz'));

      final exercise = (await saved()).single as SpecialExercise;
      expect(
        exercise.technique,
        Cluster(reps: const [3, 2, 1], pause: const Duration(seconds: 20)),
      );
      expect(exercise.sets, 3);
      expect(exercise.rest, const Duration(minutes: 3));
      expect(exercise.tracksWeight, isTrue);
      // Lista mówi, jaka to technika.
      expect(find.text('Klaster'), findsOneWidget);
      expect(find.textContaining('(3 + 2 + 1)'), findsOneWidget);
    });

    testWidgets('błąd pokazuje się przy swoim polu i znika po poprawce', (
      tester,
    ) async {
      await open(tester, const []);
      await tap(tester, find.text('Specjalistyczne'));
      await tap(tester, find.text('Drop set'));
      await enter(tester, 'Nazwa ćwiczenia', 'Uginanie');
      await enter(tester, 'Zrzuty', '9');
      await enter(tester, 'Każdy lżejszy o (%)', '90');
      await tap(tester, find.text('Zapisz'));
      expect(find.text('Zrzutów może być od 1 do 6.'), findsOneWidget);
      expect(find.text('Zrzut może być od 5 do 60% lżejszy.'), findsOneWidget);

      await enter(tester, 'Zrzuty', '1');
      expect(find.text('Zrzutów może być od 1 do 6.'), findsNothing);
      await enter(tester, 'Każdy lżejszy o (%)', '12,5');
      await tap(tester, find.text('Zapisz'));
      expect(
        ((await saved()).single as SpecialExercise).technique,
        DropSet(reps: IntRange(8, 10), drops: 1, reduction: 0.125),
      );
    });

    testWidgets('AMRAP na czas i EMOM nie pytają o to, czego nie mają', (
      tester,
    ) async {
      await open(tester, const []);
      await tap(tester, find.text('Specjalistyczne'));
      await tap(tester, find.text('AMRAP na czas'));
      expect(field('RIR'), findsNothing);
      expect(field('Powtórzenia'), findsNothing);
      expect(field('Tempo'), findsNothing);
      expect(find.text('Asystent progresji'), findsNothing);
      await enter(tester, 'Nazwa ćwiczenia', 'Pompki');
      await enter(tester, 'Czas (s)', '90');
      await tap(tester, find.text('Zapisuj ciężar'));
      await tap(tester, find.text('Zapisz i dodaj następne'));
      // Następne ćwiczenie jest tą samą techniką, bo zwykle idzie ich kilka.
      expect(textIn(tester, 'Czas (s)'), '60');
      await tap(tester, find.byTooltip('Zamknij bez zapisu'));

      final exercise = (await saved()).single as SpecialExercise;
      expect(exercise.technique, TimedAmrap(const Duration(seconds: 90)));
      expect(exercise.sets, 1);
      expect(exercise.tracksWeight, isFalse);
    });

    testWidgets('edycja otwiera pola techniki i niczego nie gubi', (
      tester,
    ) async {
      final exercise = _exercise(
        RestPause(
          reps: IntRange(12, 15),
          miniSets: 4,
          miniReps: IntRange(3, 5),
          pause: const Duration(seconds: 15),
        ),
        reserve: const [1],
        rampUp: RampUp.parse('8 x 50%'),
      );
      await open(tester, [exercise]);
      await tap(tester, find.text('Bench'));
      expect(textIn(tester, 'Pierwsza część (powt.)'), '12–15');
      expect(textIn(tester, 'Mini-serie'), '4 x 3–5');
      expect(textIn(tester, 'RIR'), '1');
      await enter(tester, 'Serie', '3');
      await tap(tester, find.text('Zapisz'));
      final changed = (await saved()).single as SpecialExercise;
      expect(changed.technique, exercise.technique);
      expect(changed.rampUp.toString(), exercise.rampUp.toString());
      expect(changed.sets, 3);
    });

    testWidgets('top set ma ciężkie i lżejsze serie, a RIR z dwóch liczb', (
      tester,
    ) async {
      await open(tester, const [], weeks: 4);
      await tap(tester, find.text('Specjalistyczne'));
      await tap(tester, find.text('Top set + back-off'));
      expect(field('Serie'), findsNothing);
      expect(find.text('Zapisuj ciężar'), findsNothing);
      await enter(tester, 'Nazwa ćwiczenia', 'Przysiad');
      await enter(tester, 'Powt. w ciężkich', '2-4');
      await enter(tester, 'Lżejsze serie', '2');
      await enter(tester, 'RIR', '1-3-3-3');
      await tap(tester, find.text('Zapisz'));
      expect(
        find.text('Podaj 1 wartość albo 3, po jednej na serię.'),
        findsOneWidget,
      );
      await enter(tester, 'RIR', '1-3');
      await enter(tester, 'Tempo', '20x1');

      await tap(tester, find.text('Dodaj zmianę'));
      final dialog = find.byType(AlertDialog);
      Future<void> change(String label, String text) => tester.enterText(
        find.descendant(of: dialog, matching: field(label)),
        text,
      );
      await change('Lżejsze serie', '3');
      await change('RIR', '0-2');
      await tester.tap(
        find.descendant(of: dialog, matching: find.text('Zapisz')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'serie 1 + 3, 2–4 powt., lżejsze 6–8 powt. −12%, RIR 0-2-2-2',
        ),
        findsOneWidget,
      );
      await tap(tester, find.text('Zapisz'));

      final exercise = (await saved()).single as StrengthExercise;
      expect(exercise.prescription, '1 × 2–4 powt. + 2 × 6–8 powt. −12%');
      expect(exercise.reserveTargets, [1, 3, 3]);
      expect(exercise.pace, '20x1');
      expect(
        exercise.inWeek(2).prescription,
        '1 × 2–4 powt. + 3 × 6–8 powt. −12%',
      );
      expect(find.text('Top set + back-off'), findsOneWidget);

      // Ponowne otwarcie pokazuje te same pola.
      await tap(tester, find.text('Przysiad'));
      expect(textIn(tester, 'Ciężkie serie'), '1');
      expect(textIn(tester, 'Lżejsze serie'), '2');
      expect(textIn(tester, 'Lżejsze o (%)'), '12');
      expect(textIn(tester, 'RIR'), '1-3-3');
      await enter(tester, 'Lżejsze o (%)', '15');
      await tap(tester, find.text('Zapisz'));
      final changed = (await saved()).single as StrengthExercise;
      expect((changed.pattern! as BackOff).reduction, 0.15);
      expect(changed.changes, hasLength(1));
    });

    testWidgets('od wybranego tygodnia klaster może być dłuższy', (
      tester,
    ) async {
      await open(tester, [_exercise(_cluster)], weeks: 4);
      await tap(tester, find.text('Bench'));
      await tap(tester, find.text('Dodaj zmianę'));
      final dialog = find.byType(AlertDialog);
      await tester.enterText(
        find.descendant(of: dialog, matching: field('Mini-serie')),
        '3-3-3',
      );
      await tester.tap(
        find.descendant(of: dialog, matching: find.text('Zapisz')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('(3 + 3 + 3) powt., 30 s między mini-seriami'),
        findsOneWidget,
      );
      await tap(tester, find.text('Zapisz'));
      final exercise = (await saved()).single;
      expect(
        (exercise.changes.single.technique! as Cluster).pause,
        _halfMinute,
        reason: 'puste pole przerwy zostawia ją bez zmian',
      );
    });
  });

  group('trening', () {
    late FakeHistoryRepository history;
    late WorkoutSession session;

    Future<void> open(
      WidgetTester tester,
      List<Exercise> exercises, {
      List<CompletedWorkout> past = const [],
      double? bodyWeightKg,
      Size size = _phone,
    }) async {
      _usePhone(tester, size);
      history = FakeHistoryRepository();
      for (final workout in past) {
        await history.add(workout);
      }
      session = WorkoutSession(
        workout: Workout(name: 'W', mainExercises: exercises),
        startedAt: DateTime(2026, 12, 23, 12),
      );
      if (bodyWeightKg != null) session.setBodyWeight(bodyWeightKg);
      await tester.pumpWidget(
        MaterialApp(
          home: SessionScreen(session: session, history: history),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder number(String label) => find.descendant(
      of: find.byWidgetPredicate(
        (widget) =>
            widget is NumberField && widget.label == label ||
            widget is NumberInput && widget.label == label,
      ),
      matching: find.byType(TextField),
    );

    String textIn(WidgetTester tester, String label) =>
        tester.widget<TextField>(number(label).first).controller!.text;

    Future<void> press(WidgetTester tester, String label) async {
      await tester.tap(find.text(label));
      await tester.pump();
    }

    Future<void> pressTooltip(WidgetTester tester, String tooltip) async {
      await tester.ensureVisible(find.byTooltip(tooltip));
      await tester.tap(find.byTooltip(tooltip));
      await tester.pump();
    }

    Future<void> enter(WidgetTester tester, String label, String text) async {
      await tester.ensureVisible(number(label).first);
      await tester.enterText(number(label).first, text);
      await tester.pump();
    }

    /// Zapisuje serię i zamyka przerwę po niej.
    Future<void> save(WidgetTester tester) async {
      await press(tester, 'Zapisz serię');
      await tester.pumpAndSettle();
      if (find.byType(RestView).evaluate().isNotEmpty) {
        await press(tester, 'Pomiń');
        await tester.pumpAndSettle();
      }
    }

    List<int> partsOf(SetResult result) => [
      for (final part in (result as SplitSetResult).parts) part.value,
    ];

    group('klaster', () {
      testWidgets('po każdej mini-serii sam rusza krótka przerwa', (
        tester,
      ) async {
        await open(tester, [_exercise(_cluster)]);
        expect(find.text('Klaster'), findsOneWidget);
        expect(find.text('Mini-seria 1'), findsOneWidget);
        expect(find.text('Zapisz serię'), findsNothing);

        await press(tester, 'Mini-seria 1 zrobiona');
        expect(find.text('0:30'), findsOneWidget);
        expect(find.text('potem mini-seria 2'), findsOneWidget);
        await tester.pump(const Duration(seconds: 12));
        expect(find.text('0:18'), findsOneWidget);

        // Koniec przerwy sam otwiera następną mini-serię.
        await tester.pump(const Duration(seconds: 18));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Mini-seria 2 zrobiona'), findsOneWidget);
        await press(tester, 'Mini-seria 2 zrobiona');
        await press(tester, 'Zacznij teraz');
        await press(tester, 'Mini-seria 3 zrobiona');

        expect(find.text('Zapisz serię'), findsOneWidget);
        await enter(tester, 'Ciężar (kg)', '100');
        await save(tester);
        final result = session.resultsFor(0).single;
        expect(result.summary, '2 + 2 + 2 powt. × 100 kg');
        // Drugi klaster zaczyna od pierwszej mini-serii i tego samego
        // ciężaru.
        expect(find.text('Seria 2 z 2'), findsOneWidget);
        expect(find.text('Mini-seria 1 zrobiona'), findsOneWidget);
        expect(textIn(tester, 'Ciężar (kg)'), '100');
      });

      testWidgets('skończony wcześniej ma tylko zrobione mini-serie', (
        tester,
      ) async {
        await open(tester, [_exercise(_cluster)]);
        await press(tester, 'Mini-seria 1 zrobiona');
        await press(tester, 'Zacznij teraz');
        await press(tester, 'Mini-seria 2 zrobiona');
        await press(tester, 'Zakończ serię');
        await save(tester);
        expect(partsOf(session.resultsFor(0).single), [2, 2]);
      });

      testWidgets('pomyłkę da się cofnąć, także po zakończeniu serii', (
        tester,
      ) async {
        await open(tester, [_exercise(_cluster)]);
        await press(tester, 'Mini-seria 1 zrobiona');
        await press(tester, 'Cofnij');
        expect(find.text('Mini-seria 1 zrobiona'), findsOneWidget);
        expect(find.text('Cofnij'), findsNothing);

        await press(tester, 'Mini-seria 1 zrobiona');
        await press(tester, 'Zakończ serię');
        await press(tester, 'Wróć do zegara');
        await press(tester, 'Mini-seria 2 zrobiona');
        await press(tester, 'Zacznij teraz');
        await press(tester, 'Mini-seria 3 zrobiona');
        // Części wyzerowane przez wcześniejszy koniec wracają do planu.
        await save(tester);
        expect(partsOf(session.resultsFor(0).single), [2, 2, 2]);
      });

      testWidgets('bez zegara wpisuje się sam wynik', (tester) async {
        await open(tester, [_exercise(_cluster)]);
        await press(tester, 'Bez zegara');
        await pressTooltip(tester, 'Mini-seria 3: mniej');
        await pressTooltip(tester, 'Mini-seria 1: więcej');
        await save(tester);
        expect(partsOf(session.resultsFor(0).single), [3, 2, 1]);
      });

      testWidgets('cofnięta seria czeka na poprawkę liczb, nie na zegar', (
        tester,
      ) async {
        await open(tester, [_exercise(_cluster)]);
        await press(tester, 'Bez zegara');
        await save(tester);
        await pressTooltip(tester, 'Cofnij serię');
        await tester.pumpAndSettle();
        expect(session.resultsFor(0), isEmpty);
        expect(find.text('Zapisz serię'), findsOneWidget);
      });

      testWidgets('rozgrzewka znika po pierwszej mini-serii', (tester) async {
        await open(tester, [
          _exercise(_cluster, rampUp: RampUp.parse('5 x 50%')),
        ]);
        expect(find.text('Serie rozgrzewkowe'), findsOneWidget);
        await press(tester, 'Mini-seria 1 zrobiona');
        expect(find.text('Serie rozgrzewkowe'), findsNothing);
        await press(tester, 'Cofnij');
        expect(find.text('Serie rozgrzewkowe'), findsOneWidget);
      });

      testWidgets('każda strona ma własny klaster, druga z liczbami '
          'pierwszej', (tester) async {
        await open(tester, [_exercise(_cluster, perSide: true)]);
        await press(tester, 'Bez zegara');
        await pressTooltip(tester, 'Mini-seria 3: mniej');
        await enter(tester, 'Ciężar (kg)', '24');
        await press(tester, 'Zapisz lewą stronę');
        await tester.pumpAndSettle();
        expect(find.text('Mini-seria 1 zrobiona'), findsOneWidget);
        await press(tester, 'Bez zegara');
        await press(tester, 'Zapisz prawą stronę');
        await tester.pumpAndSettle();
        final results = session.resultsFor(0);
        expect(results.map((result) => result.side), [Side.left, Side.right]);
        expect(partsOf(results.last), [2, 2, 1]);
        expect(results.last.weightKg, 24);
      });

      testWidgets('RIR dotyczy całej serii', (tester) async {
        await open(tester, [
          _exercise(_cluster, reserve: const [2]),
        ]);
        await press(tester, 'Bez zegara');
        await enter(tester, 'Ciężar (kg)', '90');
        await pressTooltip(tester, 'RIR 1');
        await save(tester);
        expect(session.resultsFor(0).single.reserve, 1);
      });
    });

    group('drop set', () {
      final exercise = _exercise(
        DropSet(reps: IntRange(8, 10), drops: 2, reduction: 0.2),
      );

      testWidgets('ciężary zrzutów liczą się z pierwszego', (tester) async {
        await open(tester, [exercise]);
        await enter(tester, 'Pełny ciężar: ciężar', '40');
        expect(textIn(tester, 'Zrzut 1: ciężar'), '32,5');
        expect(textIn(tester, 'Zrzut 2: ciężar'), '25');
        await enter(tester, 'Pełny ciężar: ciężar', '');
        expect(textIn(tester, 'Zrzut 1: ciężar'), '');
      });

      testWidgets('własny ciężar zrzutu zostaje', (tester) async {
        await open(tester, [exercise]);
        await enter(tester, 'Pełny ciężar: ciężar', '40');
        await enter(tester, 'Zrzut 1: ciężar', '30');
        await enter(tester, 'Pełny ciężar: ciężar', '45');
        expect(textIn(tester, 'Zrzut 1: ciężar'), '30');
        expect(textIn(tester, 'Zrzut 2: ciężar'), '27,5');

        await enter(tester, 'Pełny ciężar: powtórzenia', '10');
        await enter(tester, 'Zrzut 2: powtórzenia', '6');
        await save(tester);
        expect(
          session.resultsFor(0).single.summary,
          '10 × 45 kg + 8 × 30 kg + 6 × 27,5 kg',
        );
      });

      testWidgets('zrzut bez powtórzeń nie trafia do wyniku', (tester) async {
        await open(tester, [exercise]);
        await enter(tester, 'Pełny ciężar: ciężar', '40');
        await enter(tester, 'Zrzut 2: powtórzenia', '');
        await save(tester);
        expect(partsOf(session.resultsFor(0).single), [8, 8]);
      });

      testWidgets('z masą ciała zrzut to mniejsze obciążenie', (tester) async {
        await open(tester, [
          _exercise(
            DropSet(reps: IntRange(5, 6), drops: 1, reduction: 0.1),
            usesBodyweight: true,
          ),
        ], bodyWeightKg: 80);
        await enter(tester, 'Pełny ciężar: ciężar', '40');
        expect(textIn(tester, 'Zrzut 1: ciężar'), '27,5');
      });
    });

    group('top set z back-offem', () {
      StrengthExercise exercise({Duration rest = Duration.zero}) =>
          StrengthExercise(
            name: 'Squat',
            reps: IntRange(3, 5),
            sets: 3,
            rest: rest,
            tracksWeight: true,
            reserveTargets: const [1, 3, 3],
            pattern: BackOff(reps: IntRange(6, 8), reduction: 0.2),
          );

      testWidgets('po ciężkiej serii liczy lżejszą, już w przerwie', (
        tester,
      ) async {
        await open(tester, [exercise(rest: const Duration(minutes: 3))]);
        expect(
          find.text('Seria 1 z 3 · ${noBreak('top set')}'),
          findsOneWidget,
        );
        expect(textIn(tester, 'Powtórzenia'), '3');
        await enter(tester, 'Ciężar (kg)', '100');
        await press(tester, 'Zapisz serię');
        await tester.pumpAndSettle();
        expect(
          find.text('Seria 2 z 3 · 6–8 powt. · RIR 3 · 80 kg'),
          findsOneWidget,
        );
        await press(tester, 'Pomiń');
        await tester.pumpAndSettle();

        expect(find.text('Seria 2 z 3 · back-off'), findsOneWidget);
        expect(
          find.text('20% lżej niż najcięższa dzisiejsza seria: 80 kg'),
          findsOneWidget,
        );
        expect(textIn(tester, 'Powtórzenia'), '6');
        expect(textIn(tester, 'Ciężar (kg)'), '80');
        await enter(tester, 'Ciężar (kg)', '77,5');
        await save(tester);
        // Własna zmiana zostaje na następną serię.
        expect(textIn(tester, 'Ciężar (kg)'), '77,5');
        expect(find.textContaining('20% lżej'), findsNothing);
      });

      testWidgets('o podniesieniu ciężaru mówi tylko przy ciężkiej', (
        tester,
      ) async {
        await open(
          tester,
          [exercise()],
          past: [
            _done(16, exercise(), [
              SetResult(
                measure: Measure.reps,
                value: 5,
                weightKg: 100,
                reserve: 1,
              ),
              for (var set = 0; set < 2; set++) _reps(6, kg: 80),
            ]),
          ],
        );
        expect(
          find.text('+2,5 kg: poprzednio top set na górze zakresu'),
          findsOneWidget,
        );
        expect(textIn(tester, 'Ciężar (kg)'), '102,5');
        await save(tester);
        expect(find.textContaining('+2,5 kg'), findsNothing);
        expect(find.textContaining('Poprzednio (16'), findsOneWidget);
        expect(textIn(tester, 'Ciężar (kg)'), '82,5');
      });
    });

    group('AMRAP na czas', () {
      final exercise = _exercise(
        TimedAmrap(_halfMinute),
        sets: 1,
        tracksWeight: false,
      );

      testWidgets('odlicza przygotowanie i czas, a potem pyta o wynik', (
        tester,
      ) async {
        await open(tester, [exercise]);
        expect(find.text('0:30'), findsOneWidget);
        expect(textIn(tester, 'Powtórzenia'), '');
        await press(tester, 'Odliczaj');
        expect(find.text('Przygotuj się'), findsOneWidget);
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(seconds: 15));
        expect(find.text('0:15'), findsOneWidget);
        await tester.pump(const Duration(seconds: 15));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Gotowe'), findsOneWidget);
        await enter(tester, 'Powtórzenia', '27');
        await save(tester);
        expect(session.resultsFor(0).single.value, 27);
      });

      testWidgets('bez wpisanej liczby nie zapisuje', (tester) async {
        await open(tester, [exercise]);
        await press(tester, 'Zapisz serię');
        expect(find.text('Powtórzenia: wpisz liczbę.'), findsOneWidget);
        expect(session.resultsFor(0), isEmpty);
      });

      testWidgets('zaczyna od poprzedniego wyniku z tym samym czasem', (
        tester,
      ) async {
        await open(
          tester,
          [exercise],
          past: [
            _done(16, exercise, [_reps(25)]),
            _done(
              20,
              _exercise(
                TimedAmrap(const Duration(minutes: 2)),
                sets: 1,
                tracksWeight: false,
              ),
              [_reps(60)],
            ),
          ],
        );
        expect(textIn(tester, 'Powtórzenia'), '25');
        expect(find.textContaining('Poprzednio (16'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        final (longer, attempt) = (
          _exercise(
            TimedAmrap(const Duration(minutes: 3)),
            sets: 1,
            tracksWeight: false,
          ),
          _done(16, exercise, [_reps(25)]),
        );
        await open(tester, [longer], past: [attempt]);
        expect(textIn(tester, 'Powtórzenia'), '', reason: 'inny czas');
        expect(find.textContaining('Ostatnio przy'), findsOneWidget);
      });
    });

    group('zegar rund', () {
      final emom = _exercise(
        Emom(reps: 3, rounds: 4),
        sets: 1,
        tracksWeight: false,
      );

      testWidgets('EMOM sam zmienia rundy', (tester) async {
        await open(tester, [emom]);
        expect(find.text('4:00'), findsOneWidget);
        await press(tester, 'Odliczaj');
        expect(find.text('Przygotuj się'), findsOneWidget);
        expect(find.text('Runda\u00A01'), findsOneWidget);
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Runda 1 z 4'), findsOneWidget);
        expect(find.text('3 powt.'), findsOneWidget);
        await tester.pump(const Duration(minutes: 1));
        expect(find.text('Runda 2 z 4'), findsOneWidget);
        await tester.pump(const Duration(minutes: 3));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Gotowe'), findsOneWidget);
        await save(tester);
        expect(session.resultsFor(0).single.summary, '3 + 3 + 3 + 3 powt.');
      });

      testWidgets('zatrzymany zegar wpisuje zrobione rundy', (tester) async {
        await open(tester, [emom]);
        await press(tester, 'Odliczaj');
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(seconds: 130));
        expect(find.text('Runda 3 z 4'), findsOneWidget);
        await tester.ensureVisible(find.text('Zatrzymaj zegar'));
        await press(tester, 'Zatrzymaj zegar');
        expect(textIn(tester, 'Zrobione rundy'), '2');
        await save(tester);
        expect(partsOf(session.resultsFor(0).single), [3, 3]);
      });

      testWidgets('rund nie może być więcej niż w planie', (tester) async {
        await open(tester, [emom]);
        await enter(tester, 'Zrobione rundy', '5');
        await press(tester, 'Zapisz serię');
        expect(find.text('Zrobione rundy: podaj od 1 do 4.'), findsOneWidget);
        expect(session.resultsFor(0), isEmpty);
      });

      testWidgets('powtórzenia na czas mają w wyniku sekundy', (tester) async {
        await open(tester, [
          _exercise(
            TimedReps(
              count: 3,
              seconds: IntRange(4, 6),
              pause: const Duration(seconds: 5),
            ),
            tracksWeight: false,
          ),
        ]);
        // 3 × 6 s i dwie przerwy po 5 s.
        expect(find.text('0:28'), findsOneWidget);
        await press(tester, 'Odliczaj');
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Powtórzenie 1 z 3'), findsOneWidget);
        // Zapis w trakcie zatrzymuje zegar, a następna seria ma nowy.
        await pressTooltip(tester, 'Powtórzenie 3: mniej');
        await save(tester);
        expect(session.resultsFor(0).single.summary, '6 + 6 + 5 s');
        expect(find.text('Odliczaj'), findsOneWidget);
      });
    });

    testWidgets('wszystkie techniki mieszczą się na małym telefonie', (
      tester,
    ) async {
      for (final technique in <Technique>[
        Cluster(reps: List.filled(12, 1), pause: _halfMinute),
        RestPause(
          reps: IntRange(12, 15),
          miniSets: 5,
          miniReps: IntRange(3, 5),
          pause: const Duration(seconds: 15),
        ),
        DropSet(reps: IntRange(8, 10), drops: 4, reduction: 0.2),
        TimedReps(count: 6, seconds: IntRange(4, 6)),
        TimedAmrap(const Duration(minutes: 20)),
        Emom(reps: 12, rounds: 20),
      ]) {
        tester.platformDispatcher.textScaleFactorTestValue = 1.4;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await open(tester, [
          _exercise(technique, name: 'Wyciskanie sztangi leżąc na ławce'),
        ], size: const Size(320, 568));
        expect(tester.takeException(), isNull, reason: technique.name);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('podgląd treningu mówi, jaka to technika', (tester) async {
    _usePhone(tester);
    final workout = Workout(
      name: 'A',
      mainExercises: [
        _exercise(_cluster),
        StrengthExercise(
          name: 'Squat',
          reps: IntRange(3, 5),
          sets: 4,
          tracksWeight: true,
          pattern: BackOff(reps: IntRange(6, 8), reduction: 0.12),
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: WorkoutPreviewScreen(
          plan: TrainingPlan(id: 'plan', name: 'Plan', workouts: [workout]),
          workout: workout,
          history: FakeHistoryRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Klaster'), findsOneWidget);
    expect(find.text('Top set + back-off'), findsOneWidget);
    expect(
      find.text(
        '${keepUnits('1 × 3–5 powt.')} +\n'
        '${keepUnits('3 × 6–8 powt. −12%')}',
      ),
      findsOneWidget,
    );
  });

  group('postępy', () {
    Future<void> open(WidgetTester tester, List<CompletedWorkout> past) async {
      _usePhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: ExerciseProgressScreen(
            summary: TrainingHistory(past).exercises.single,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('AMRAP na czas zaczyna od wykresu powtórzeń', (tester) async {
      final amrap = _exercise(TimedAmrap(_halfMinute), sets: 1);
      await open(tester, [
        _done(9, amrap, [_reps(20, kg: 16)]),
        _done(16, amrap, [_reps(26, kg: 16)]),
        _done(20, amrap, [_reps(24, kg: 20)]),
      ]);
      // Ostatnio i najlepiej to dwa różne treningi.
      expect(find.text('24 powt.'), findsOneWidget);
      expect(find.text('26 powt.'), findsOneWidget);
      expect(
        find.textContaining('z zapisem maks. powt. w 30 s,'),
        findsOneWidget,
      );
      await tester.tap(find.text('Największy ciężar'));
      await tester.pumpAndSettle();
      expect(find.text('20 kg'), findsWidgets);
    });

    testWidgets('klaster zaczyna od ciężaru i nie udaje 1RM', (tester) async {
      SetResult cluster(double kg) => SplitSetResult.even(
        measure: Measure.reps,
        values: const [2, 2, 2],
        weightKg: kg,
      );
      await open(tester, [
        _done(9, _exercise(_cluster), [cluster(90)]),
        _done(16, _exercise(_cluster), [cluster(92.5)]),
      ]);
      expect(find.text('92,5 kg'), findsWidgets);
      expect(find.text('Szacowany 1RM'), findsNothing);
      await tester.tap(find.text('Wynik serii'));
      await tester.pumpAndSettle();
      expect(find.text('6 powt.'), findsWidgets);
    });

    testWidgets('bez ciężaru jest sam wynik serii, bez przełącznika', (
      tester,
    ) async {
      final emom = _exercise(
        Emom(reps: 3, rounds: 4),
        sets: 1,
        tracksWeight: false,
      );
      await open(tester, [
        _done(16, emom, [
          SplitSetResult.even(measure: Measure.reps, values: const [3, 3, 3]),
        ]),
      ]);
      expect(find.text('9 powt.'), findsWidgets);
      expect(find.text('Wynik serii'), findsNothing);
    });
  });
}
