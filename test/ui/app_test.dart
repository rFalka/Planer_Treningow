import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/plan_repository.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/side_sets.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/workout_session.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/session_screen.dart';
import 'package:planer_treningow/ui/theme.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';
import 'package:planer_treningow/ui/widgets/progress_chart.dart';
import 'package:planer_treningow/ui/widgets/rest_bar.dart';
import 'package:planer_treningow/ui/widgets/rest_view.dart';

import 'fakes.dart';

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is NumberField && widget.label == label,
  ),
  matching: find.byType(TextField),
);

/// Ustawia rozmiar ekranu; domyślny w testach to poziome 800 × 600.
void _useScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

const _typicalPhone = Size(412, 892);

/// Szerokość najmniejszego iPhone'a.
const _smallPhone = Size(320, 568);

void main() {
  late FakeHistoryRepository history;

  setUp(() => history = FakeHistoryRepository());

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> tapTooltip(WidgetTester tester, String tooltip) async {
    // Przewijanie bez potrzeby mogłoby przesunąć też stronę ćwiczenia.
    if (find.byTooltip(tooltip).hitTestable().evaluate().isEmpty) {
      await tester.ensureVisible(find.byTooltip(tooltip));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
  }

  /// Przechodzi od listy treningów do pierwszego ćwiczenia.
  Future<void> startWorkout(
    WidgetTester tester, {
    Size screen = _typicalPhone,
    AppSettings settings = const AppSettings(),
    bool assistantEnabled = true,
  }) async {
    _useScreen(tester, screen);
    await tester.pumpWidget(
      PlannerApp(
        plans: FakePlanRepository(),
        samples: FakePlanRepository([
          shortPlan.copyWith(assistantEnabled: assistantEnabled),
        ]),
        history: history,
        clients: FakeClientRepository(),
        settings: SettingsController(FakeSettingsRepository(), settings),
      ),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Plan testowy');
    await tapTooltip(tester, 'Rozpocznij: Krótki trening');
  }

  /// Zapisuje serię i pomija przerwę, która po niej rusza.
  Future<void> saveSet(WidgetTester tester) async {
    await tester.tap(find.text('Zapisz serię'));
    await tester.pump(const Duration(seconds: 1));
    if (find.byType(RestView).evaluate().isNotEmpty) {
      await tester.tap(find.text('Pomiń'));
      await tester.pumpAndSettle();
    }
  }

  Future<void> swipeToNext(WidgetTester tester) async {
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
  }

  Future<void> swipeToPrevious(WidgetTester tester) async {
    await tester.fling(find.byType(PageView), const Offset(400, 0), 1000);
    await tester.pumpAndSettle();
  }

  testWidgets('cały trening: od wyboru do historii', (tester) async {
    await startWorkout(tester);
    expect(find.text('Arm Circles'), findsOneWidget);
    expect(find.text('Zapisz serię'), findsNothing);

    await swipeToNext(tester);
    expect(find.text('Squat'), findsOneWidget);
    expect(
      find.text(keepUnits('2 × 6–8 powt. · RIR 2-1 · tempo\u00A030x1')),
      findsOneWidget,
    );

    await tester.enterText(_field('Powtórzenia'), '8');
    await tester.enterText(_field('Ciężar (kg)'), '62,5');
    await tapTooltip(tester, 'RIR 2 (cel)');
    await saveSet(tester);
    expect(find.text('8 powt. × 62,5 kg · RIR 2'), findsOneWidget);
    expect(find.text('Seria 2 z 2'), findsOneWidget);

    // Druga seria podpowiada ciężar z pierwszej, a po niej przerwa prowadzi
    // już do następnego ćwiczenia.
    await saveSet(tester);
    expect(find.text('Farmers Carry'), findsOneWidget);
    await swipeToPrevious(tester);
    expect(find.text('6 powt. × 62,5 kg'), findsOneWidget);
    expect(find.text('Zapisz serię'), findsNothing);

    await tapText(tester, 'Następne');
    await saveSet(tester);
    await tapText(tester, 'Zakończ trening');

    expect(find.text('Trening ukończony'), findsOneWidget);
    expect(history.saved.single.totalSets, 3);

    await tapText(tester, 'Wróć do treningów');
    await tapTooltip(tester, 'Wstecz');
    await tapText(tester, 'Postępy');
    await tapText(tester, 'Krótki trening');
    expect(find.text('Seria 1: 3 długości'), findsOneWidget);
  });

  testWidgets('poprzedni trening podpowiada ciężar ze skokiem', (tester) async {
    final squat = shortWorkout.steps[1].exercise;
    SetResult set(int reserve) => SetResult(
      measure: Measure.reps,
      value: 8,
      weightKg: 60,
      reserve: reserve,
    );
    final lastWeek = _daysAgo(7);
    history.saved.add(
      CompletedWorkout(
        workoutName: 'Krótki trening',
        startedAt: lastWeek,
        finishedAt: lastWeek.add(const Duration(hours: 1)),
        logs: [
          ExerciseLog(
            exerciseName: 'Squat',
            exercise: squat,
            results: [set(2), set(1)],
          ),
        ],
      ),
    );
    String weight() =>
        tester.widget<TextField>(_field('Ciężar (kg)')).controller!.text;

    await startWorkout(tester);
    await swipeToNext(tester);
    expect(
      find.textContaining(keepUnits('): 8 powt. × 60 kg · RIR 2')),
      findsOneWidget,
    );
    expect(
      find.text('+2,5 kg: poprzednio wszystkie serie na górze zakresu'),
      findsOneWidget,
    );
    expect(weight(), '62,5');
    // Rozgrzewka liczy się od podpowiedzianego ciężaru.
    expect(
      tester.widget<TextField>(_field('Ciężar docelowy')).controller!.text,
      '62,5',
    );

    await tester.enterText(_field('Powtórzenia'), '8');
    await saveSet(tester);
    expect(
      find.textContaining(keepUnits('): 8 powt. × 60 kg · RIR 1')),
      findsOneWidget,
    );
    expect(weight(), '62,5');
  });

  group('asystent progresji', () {
    /// Tydzień temu przysiad 2 × 7 przy 60 kg, poniżej górnej granicy 8.
    void addShortOfTop() {
      final lastWeek = _daysAgo(7);
      history.saved.add(
        CompletedWorkout(
          workoutName: 'Krótki trening',
          startedAt: lastWeek,
          finishedAt: lastWeek.add(const Duration(hours: 1)),
          logs: [
            ExerciseLog(
              exerciseName: 'Squat',
              exercise: shortWorkout.steps[1].exercise,
              results: [
                for (final reserve in [2, 1])
                  SetResult(
                    measure: Measure.reps,
                    value: 7,
                    weightKg: 60,
                    reserve: reserve,
                  ),
              ],
            ),
          ],
        ),
      );
    }

    String weight(WidgetTester tester) =>
        tester.widget<TextField>(_field('Ciężar (kg)')).controller!.text;

    testWidgets('poniżej góry zakresu podpowiada cel powtórzeń', (
      tester,
    ) async {
      addShortOfTop();
      await startWorkout(tester);
      await swipeToNext(tester);

      expect(find.text('Ten sam ciężar, cel: 8 powt.'), findsOneWidget);
      expect(weight(tester), '60');
    });

    testWidgets(
      'wyłączony w ustawieniach daje sam ciężar z poprzedniego razu',
      (tester) async {
        addShortOfTop();
        await startWorkout(
          tester,
          settings: const AppSettings(suggestsWeights: false),
        );
        await swipeToNext(tester);

        expect(find.textContaining('cel:'), findsNothing);
        expect(weight(tester), '60');
      },
    );

    testWidgets('plan z wyłączonym asystentem nie podpowiada skoku', (
      tester,
    ) async {
      final lastWeek = _daysAgo(7);
      history.saved.add(
        CompletedWorkout(
          workoutName: 'Krótki trening',
          startedAt: lastWeek,
          finishedAt: lastWeek.add(const Duration(hours: 1)),
          logs: [
            ExerciseLog(
              exerciseName: 'Squat',
              exercise: shortWorkout.steps[1].exercise,
              results: [
                for (final reserve in [2, 1])
                  SetResult(
                    measure: Measure.reps,
                    value: 8,
                    weightKg: 60,
                    reserve: reserve,
                  ),
              ],
            ),
          ],
        ),
      );
      await startWorkout(tester, assistantEnabled: false);
      await swipeToNext(tester);

      expect(find.textContaining('na górze zakresu'), findsNothing);
      expect(weight(tester), '60');
    });
  });

  group('asystent w trakcie treningu', () {
    testWidgets('seria lżejsza niż w planie daje przycisk na następną', (
      tester,
    ) async {
      await startWorkout(tester);
      await swipeToNext(tester);
      await tester.enterText(_field('Powtórzenia'), '8');
      await tester.enterText(_field('Ciężar (kg)'), '60');
      await tapTooltip(tester, 'RIR 4');
      await saveSet(tester);

      expect(find.text('Seria 1: RIR 4 zamiast 2'), findsOneWidget);
      await tapText(tester, 'Następna seria: 62,5 kg?');
      expect(
        tester.widget<TextField>(_field('Ciężar (kg)')).controller!.text,
        '62,5',
      );
      expect(find.text('Następna seria: 62,5 kg?'), findsNothing);
    });

    testWidgets('propozycję można odrzucić, a ustawienie ją wyłącza', (
      tester,
    ) async {
      await startWorkout(tester);
      await swipeToNext(tester);
      await tester.enterText(_field('Ciężar (kg)'), '60');
      await tapTooltip(tester, 'RIR 4');
      await saveSet(tester);
      await tapTooltip(tester, 'Bez zmian');
      expect(find.textContaining('Następna seria'), findsNothing);
      expect(
        tester.widget<TextField>(_field('Ciężar (kg)')).controller!.text,
        '60',
      );
    });

    testWidgets('wyłączona w ustawieniach nie pojawia się', (tester) async {
      await startWorkout(
        tester,
        settings: const AppSettings(correctsSets: false),
      );
      await swipeToNext(tester);
      await tester.enterText(_field('Ciężar (kg)'), '60');
      await tapTooltip(tester, 'RIR 4');
      await saveSet(tester);

      expect(find.textContaining('Następna seria'), findsNothing);
    });

    testWidgets('po przerwie ciężar o 5% niższy', (tester) async {
      final before = _daysAgo(10);
      history.saved.add(
        CompletedWorkout(
          workoutName: 'Krótki trening',
          startedAt: before,
          finishedAt: before.add(const Duration(hours: 1)),
          logs: [
            ExerciseLog(
              exerciseName: 'Squat',
              exercise: shortWorkout.steps[1].exercise,
              results: [
                for (final reserve in [2, 1])
                  SetResult(
                    measure: Measure.reps,
                    value: 7,
                    weightKg: 100,
                    reserve: reserve,
                  ),
              ],
            ),
          ],
        ),
      );
      await startWorkout(tester);
      await swipeToNext(tester);

      expect(
        find.text('−5% po 10 dniach przerwy, te same powtórzenia'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(_field('Ciężar (kg)')).controller!.text,
        '95',
      );
    });

    testWidgets('w lżejszym tygodniu trening ma mniej serii i wyższy RIR', (
      tester,
    ) async {
      await startWorkout(
        tester,
        settings: AppSettings(
          lighterWeekFrom: clock.now().subtract(const Duration(days: 1)),
        ),
      );
      await swipeToNext(tester);

      expect(
        find.text(keepUnits('2 × 6–8 powt. · RIR 4-3 · tempo\u00A030x1')),
        findsOneWidget,
      );
    });

    testWidgets('lżejszy tydzień nie zmienia planu od trenera', (tester) async {
      _useScreen(tester, _typicalPhone);
      final fromTrainer = TrainingPlan(
        id: 'od-trenera',
        name: 'Plan od trenera',
        workouts: [shortWorkout],
        source: PlanSource(originId: 'x', sharedAt: DateTime(2026, 12)),
      );
      await tester.pumpWidget(
        PlannerApp(
          plans: FakePlanRepository([fromTrainer]),
          samples: FakePlanRepository(),
          history: history,
          clients: FakeClientRepository(),
          settings: SettingsController(
            FakeSettingsRepository(),
            AppSettings(lighterWeekFrom: clock.now()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Lżejszy tydzień do'), findsOneWidget);
      await tapTooltip(tester, 'Rozpocznij: Krótki trening');
      await swipeToNext(tester);

      expect(
        find.text(keepUnits('2 × 6–8 powt. · RIR 2-1 · tempo\u00A030x1')),
        findsOneWidget,
      );
    });

    testWidgets('AMRAP z planu: „A” w RIR i seria do upadku', (tester) async {
      _useScreen(tester, _typicalPhone);
      final squat = shortWorkout.steps[1].exercise as StrengthExercise;
      final amrapPlan = TrainingPlan(
        id: 'amrap',
        name: 'Plan AMRAP',
        workouts: [
          Workout(
            name: 'Test',
            mainExercises: [
              squat.copyWith(reserveTargets: [2, 0], amrapSets: {1}),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        PlannerApp(
          plans: FakePlanRepository([amrapPlan]),
          samples: FakePlanRepository(),
          history: history,
          clients: FakeClientRepository(),
          settings: SettingsController(FakeSettingsRepository()),
        ),
      );
      await tester.pumpAndSettle();
      await tapTooltip(tester, 'Rozpocznij: Test');

      expect(find.textContaining('RIR\u00A02-A'), findsOneWidget);
      await tester.enterText(_field('Ciężar (kg)'), '60');
      await tapTooltip(tester, 'RIR 2 (cel)');
      await saveSet(tester);
      final chip = tester.widget<FilterChip>(
        find.widgetWithText(FilterChip, 'Do upadku (AMRAP)'),
      );
      expect(chip.selected, isTrue);
      await tester.enterText(_field('Powtórzenia'), '11');
      await saveSet(tester);
      await tapTooltip(tester, 'Zakończ trening');

      final last = history.saved.single.logs.single.results.last;
      expect(last.toFailure, isTrue);
      expect(last.reserve, 0);
      expect(
        find.textContaining('11 powt. × 60 kg · do upadku'),
        findsOneWidget,
      );
    });
  });

  group('sygnały po treningu', () {
    /// Dziesięć treningów co 3–4 dni z tym samym wynikiem: zastój.
    void addPlateau() {
      final squat = shortWorkout.steps[1].exercise;
      for (var index = 0; index < 10; index++) {
        final day = _daysAgo(36 - index * 7 ~/ 2);
        history.saved.add(
          CompletedWorkout(
            workoutName: 'Krótki trening',
            startedAt: day,
            finishedAt: day.add(const Duration(hours: 1)),
            logs: [
              ExerciseLog(
                exerciseName: 'Squat',
                exercise: squat,
                results: [
                  for (final reserve in [2, 1])
                    SetResult(
                      measure: Measure.reps,
                      value: 7,
                      weightKg: 100,
                      reserve: reserve,
                    ),
                ],
              ),
            ],
          ),
        );
      }
    }

    Future<void> finishSameAsBefore(WidgetTester tester) async {
      await swipeToNext(tester);
      await tester.enterText(_field('Powtórzenia'), '7');
      await tester.enterText(_field('Ciężar (kg)'), '100');
      await tapTooltip(tester, 'RIR 2 (cel)');
      await saveSet(tester);
      await tapTooltip(tester, 'Zakończ trening');
      await tapText(tester, 'Zakończ i zapisz');
    }

    testWidgets('zastój proponuje lżejszy tydzień', (tester) async {
      addPlateau();
      final settings = SettingsController(FakeSettingsRepository());
      _useScreen(tester, _typicalPhone);
      await tester.pumpWidget(
        PlannerApp(
          plans: FakePlanRepository(),
          samples: FakePlanRepository([shortPlan]),
          history: history,
          clients: FakeClientRepository(),
          settings: settings,
        ),
      );
      await tester.pumpAndSettle();
      await tapText(tester, 'Plan testowy');
      await tapTooltip(tester, 'Rozpocznij: Krótki trening');
      await finishSameAsBefore(tester);

      expect(find.text('Zastój'), findsOneWidget);
      await tapText(tester, 'Zacznij lżejszy tydzień');
      expect(settings.current.isLighterWeek(clock.now()), isTrue);
      expect(find.textContaining('Lżejszy tydzień trwa do'), findsOneWidget);
    });

    testWidgets('wyłączone w ustawieniach albo w planie nie pojawiają się', (
      tester,
    ) async {
      addPlateau();
      await startWorkout(
        tester,
        settings: const AppSettings(showsSignals: false),
      );
      await finishSameAsBefore(tester);
      expect(find.text('Trening ukończony'), findsOneWidget);
      expect(find.text('Zastój'), findsNothing);
    });

    testWidgets('plan bez asystenta nie ma sygnałów', (tester) async {
      addPlateau();
      await startWorkout(tester, assistantEnabled: false);
      await finishSameAsBefore(tester);
      expect(find.text('Trening ukończony'), findsOneWidget);
      expect(find.text('Zastój'), findsNothing);
    });
  });

  group('data testu', () {
    final squat = StrengthExercise(
      name: 'Squat',
      reps: IntRange(5, 5),
      sets: 4,
      tracksWeight: true,
      reserveTargets: const [2, 2, 1, 1],
    );
    final curl = StrengthExercise(
      name: 'Curl',
      reps: IntRange(10, 12),
      sets: 3,
      tracksWeight: true,
      reserveTargets: const [1],
      isIsolation: true,
    );

    TrainingPlan planWithTest(
      int daysToTest, {
      TaperMode taper = TaperMode.days7,
    }) {
      final now = clock.now();
      return TrainingPlan(
        id: 'sila',
        name: 'Siła',
        workouts: [
          Workout(name: 'Nogi', mainExercises: [squat, curl]),
        ],
        fixedTests: [
          TestDay(
            date: DateTime(now.year, now.month, now.day + daysToTest),
            taper: taper,
            exercises: [
              TestedExercise(name: 'Squat', kind: TestKind.oneRepMax),
            ],
          ),
        ],
      );
    }

    /// Pięć tygodni przysiadów na zmianę po 5 i 8 powtórzeń.
    void addSquatHistory() {
      for (var index = 0; index < 10; index++) {
        final day = _daysAgo(36 - index * 7 ~/ 2);
        final heavy = index.isEven;
        history.saved.add(
          CompletedWorkout(
            workoutName: 'Nogi',
            startedAt: day,
            finishedAt: day.add(const Duration(hours: 1)),
            logs: [
              ExerciseLog(
                exerciseName: 'Squat',
                exercise: squat,
                results: [
                  for (var set = 0; set < 4; set++)
                    SetResult(
                      measure: Measure.reps,
                      value: heavy ? 5 : 8,
                      weightKg: heavy ? 100 : 87.5,
                      reserve: 2,
                    ),
                ],
              ),
            ],
          ),
        );
      }
    }

    Future<void> openPlans(WidgetTester tester, TrainingPlan plan) async {
      _useScreen(tester, _typicalPhone);
      await tester.pumpWidget(
        PlannerApp(
          plans: FakePlanRepository([plan]),
          samples: FakePlanRepository(),
          history: history,
          clients: FakeClientRepository(),
          settings: SettingsController(FakeSettingsRepository()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('karta testu: odliczanie, taper i prognoza', (tester) async {
      addSquatHistory();
      await openPlans(tester, planWithTest(10, taper: TaperMode.days14));

      expect(find.textContaining('· za 10 dni'), findsOneWidget);
      expect(find.textContaining('Trwa taper'), findsOneWidget);
      expect(find.textContaining('kg ('), findsOneWidget);
      expect(find.text('Rozpocznij test'), findsNothing);
    });

    testWidgets('w taperze mniej serii, ten sam RIR i bez izolacji', (
      tester,
    ) async {
      await openPlans(tester, planWithTest(5));
      await tapText(tester, 'Nogi');
      expect(find.text('Taper przed testem'), findsOneWidget);
      expect(find.text('Curl'), findsNothing);
      await tapText(tester, 'Rozpocznij trening');

      expect(find.text(keepUnits('2 × 5 powt. · RIR 2-1')), findsOneWidget);
    });

    testWidgets('dzień testu: podejścia z podpowiedzią ciężaru', (
      tester,
    ) async {
      addSquatHistory();
      await openPlans(tester, planWithTest(0));
      expect(find.textContaining('Dziś test'), findsOneWidget);
      await tapText(tester, 'Rozpocznij test');

      expect(find.text('Squat'), findsOneWidget);
      expect(find.textContaining('Prognoza:'), findsNothing);
      double weight() => double.parse(
        tester
            .widget<TextField>(_field('Ciężar (kg)'))
            .controller!
            .text
            .replaceAll(',', '.'),
      );
      final opener = weight();
      expect(opener, greaterThan(90));
      await tester.enterText(_field('Powtórzenia'), '1');
      await tapTooltip(tester, 'RIR 2 (cel)');
      await saveSet(tester);

      expect(find.text('Podejście 1 udane, RIR 2'), findsOneWidget);
      final next = find.textContaining('Następne podejście: ');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(weight(), greaterThan(opener));
    });

    testWidgets('ekran ćwiczenia pokazuje prognozę na test', (tester) async {
      addSquatHistory();
      await openPlans(tester, planWithTest(1));
      await tapText(tester, 'Postępy');
      await tapText(tester, 'Ćwiczenia');
      await tapText(tester, 'Squat');

      expect(find.textContaining('Test 1RM ·'), findsOneWidget);
      expect(find.textContaining('(jutro)'), findsOneWidget);
      expect(find.textContaining('Prognoza na dzień testu:'), findsOneWidget);
    });
  });

  testWidgets('ćwiczenie na czas odlicza po przygotowaniu', (tester) async {
    await startWorkout(tester);
    expect(find.text('10 s'), findsOneWidget);
    await tester.tap(find.text('Odliczaj'));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Przygotuj się'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    expect(find.text('Przygotuj się'), findsNothing);
    expect(find.text('0:30'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('0:20'), findsOneWidget);

    await tester.tap(find.text('Pauza'));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('0:20'), findsOneWidget);

    await tester.tap(find.text('Wznów'));
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('Gotowe'), findsOneWidget);
  });

  testWidgets('przygotowanie można zmienić, pominąć i wyłączyć', (
    tester,
  ) async {
    await startWorkout(tester);
    await tapTooltip(tester, 'Dłuższe przygotowanie');
    expect(find.text('15 s'), findsOneWidget);
    await tester.tap(find.text('Odliczaj'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byTooltip('Dłuższe przygotowanie'), findsNothing);
    await tester.tap(find.text('Zacznij teraz'));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('0:25'), findsOneWidget);

    await tester.tap(find.text('Od nowa'));
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tapTooltip(tester, 'Krótsze przygotowanie');
    }
    expect(find.text('brak'), findsOneWidget);
    await tester.tap(find.text('Odliczaj'));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('0:25'), findsOneWidget);
    await tester.tap(find.text('Pauza'));
    await tester.pump();
  });

  group('przerwa', () {
    Future<void> saveFirstSet(WidgetTester tester) async {
      await startWorkout(tester);
      await swipeToNext(tester);
      await tester.tap(find.text('Zapisz serię'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('rusza po zapisaniu serii i prowadzi do następnej', (
      tester,
    ) async {
      await saveFirstSet(tester);
      expect(find.text('Przerwa po serii'), findsOneWidget);
      expect(find.text('Zapisano: 6 powt.'), findsOneWidget);
      expect(find.text('2:59'), findsOneWidget);
      expect(find.text('Następna seria'), findsOneWidget);
      expect(find.text('Seria 2 z 2 · 6–8 powt. · RIR 1'), findsOneWidget);

      await tester.pump(const Duration(seconds: 179));
      expect(find.text('Koniec przerwy'), findsOneWidget);
      await tapText(tester, 'Dalej');
      expect(find.byType(RestView), findsNothing);
      expect(find.text('Seria 2 z 2'), findsOneWidget);
    });

    testWidgets('można ją przedłużyć', (tester) async {
      await saveFirstSet(tester);
      await tester.tap(find.text('+ 30 s'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('3:28'), findsOneWidget);
      await tester.tap(find.text('Pomiń'));
      await tester.pumpAndSettle();
      expect(find.byType(RestView), findsNothing);
    });

    testWidgets('po zwinięciu trwa na pasku w każdym ćwiczeniu', (
      tester,
    ) async {
      await saveFirstSet(tester);
      await tester.tap(find.byTooltip('Zwiń przerwę'));
      await tester.pump(const Duration(seconds: 59));
      expect(find.byType(RestView), findsNothing);
      expect(find.text('2:00'), findsOneWidget);

      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 59));
      expect(find.text('Farmers Carry'), findsOneWidget);
      expect(find.text('1:00'), findsOneWidget);

      await tester.tap(find.byType(RestBar));
      await tester.pump(const Duration(seconds: 60));
      expect(find.text('Koniec przerwy'), findsOneWidget);
    });

    testWidgets('cofnięcie w telefonie zwija przerwę, a nie trening', (
      tester,
    ) async {
      await saveFirstSet(tester);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RestBar), findsOneWidget);
      expect(find.text('Squat'), findsOneWidget);
      await tester.tap(find.text('Pomiń'));
      await tester.pumpAndSettle();
      expect(find.byType(RestBar), findsNothing);
    });

    testWidgets('można ją włączyć ręcznie, np. między rozgrzewkowymi', (
      tester,
    ) async {
      await startWorkout(tester);
      await swipeToNext(tester);
      await tester.tap(find.text('3 min'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('2:50'), findsOneWidget);
      expect(history.saved, isEmpty);
    });

    testWidgets('po pierwszej stronie odlicza się czas do drugiej', (
      tester,
    ) async {
      final workout = Workout(
        name: 'A',
        mainExercises: [
          StrengthExercise(
            name: 'Raise',
            reps: IntRange(12, 15),
            sets: 2,
            rest: const Duration(minutes: 2),
            sideRest: const Duration(minutes: 1),
            perSide: true,
            tracksWeight: true,
          ),
          StrengthExercise(name: 'Fly', reps: IntRange.exactly(12)),
        ],
      );
      final session = WorkoutSession(
        workout: workout,
        startedAt: DateTime(2026),
      );
      _useScreen(tester, _typicalPhone);
      await tester.pumpWidget(
        MaterialApp(
          home: SessionScreen(session: session, history: history),
        ),
      );
      // Użytkownik zaczyna od prawej strony.
      await tester.tap(find.text('Prawa strona'));
      await tester.pump();
      await tester.enterText(_field('Powtórzenia'), '14');
      await tester.enterText(_field('Ciężar (kg)'), '7,5');
      await tester.tap(find.text('Zapisz prawą stronę'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('Zmiana strony'), findsOneWidget);
      expect(find.text('0:50'), findsOneWidget);
      expect(find.text('Druga strona'), findsOneWidget);
      expect(
        find.text('Seria 1 z 2 · lewa strona · 12–15 powt. na stronę'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 50));
      await tester.tap(find.text('Dalej'));
      await tester.pumpAndSettle();

      // Druga strona podpowiada wynik pierwszej.
      expect(find.text('Seria 1 z 2 · lewa strona'), findsOneWidget);
      for (final (label, text) in [
        ('Powtórzenia', '14'),
        ('Ciężar (kg)', '7,5'),
      ]) {
        final field = tester.widget<TextField>(_field(label));
        expect(field.controller?.text, text);
      }
      await tester.enterText(_field('Powtórzenia'), '12');
      await tester.tap(find.text('Zapisz lewą stronę'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('Przerwa po serii'), findsOneWidget);
      expect(find.text('1:50'), findsOneWidget);
      expect(find.text('Następna seria'), findsOneWidget);
      await tester.tap(find.text('Pomiń'));
      await tester.pumpAndSettle();

      // Kolejna seria zaczyna się od tej samej strony co poprzednia.
      expect(find.text('Seria 2 z 2'), findsOneWidget);
      expect(find.text('Zapisz prawą stronę'), findsOneWidget);
      expect(find.text('Seria 1 · prawa strona'), findsOneWidget);
      expect(find.text('Seria 1 · lewa strona'), findsOneWidget);
      expect(session.resultsFor(0).map((result) => result.value), [14, 12]);
    });

    testWidgets('dodatkową serię robi tylko strona z większą ich liczbą', (
      tester,
    ) async {
      final session = WorkoutSession(
        startedAt: DateTime(2026),
        workout: Workout(
          name: 'A',
          mainExercises: [
            StrengthExercise(
              name: 'Split Squat',
              reps: IntRange.exactly(8),
              sideSets: SideSets(left: 1, right: 2),
              rest: const Duration(minutes: 2),
              perSide: true,
            ),
          ],
        ),
      );
      _useScreen(tester, _typicalPhone);
      await tester.pumpWidget(
        MaterialApp(
          home: SessionScreen(session: session, history: history),
        ),
      );
      expect(find.text(keepUnits('P: 2, L: 1 × 8 powt.')), findsOneWidget);
      await tester.tap(find.text('Zapisz lewą stronę'));
      await tester.pump();
      expect(find.text('Seria 1 z 2 · prawa strona'), findsOneWidget);
      await tester.tap(find.text('Zapisz prawą stronę'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text('Seria 2 z 2 · prawa strona · 8 powt. na stronę'),
        findsOneWidget,
      );
      await tester.tap(find.text('Pomiń'));
      await tester.pumpAndSettle();

      // Lewa skończyła, więc nie ma czego wybierać.
      expect(find.text('Seria 2 z 2 · prawa strona'), findsOneWidget);
      expect(find.text('Lewa strona'), findsNothing);
      await tester.tap(find.text('Zapisz prawą stronę'));
      await tester.pumpAndSettle();
      expect(session.isStepComplete(0), isTrue);
      expect(find.text('Seria 2 · prawa strona'), findsOneWidget);
      expect(find.text('Zapisz lewą stronę'), findsNothing);
    });

    testWidgets('strona z planu nie daje wyboru', (tester) async {
      final workout = Workout(
        name: 'A',
        mainExercises: [
          StrengthExercise(
            name: 'Raise',
            reps: IntRange.exactly(12),
            perSide: true,
            startSide: Side.left,
          ),
        ],
      );
      _useScreen(tester, _typicalPhone);
      await tester.pumpWidget(
        MaterialApp(
          home: SessionScreen(
            session: WorkoutSession(
              workout: workout,
              startedAt: DateTime(2026),
            ),
            history: history,
          ),
        ),
      );
      expect(find.text('Seria 1 z 1 · lewa strona'), findsOneWidget);
      expect(find.text('Prawa strona'), findsNothing);
      // Bez przerwy między stronami formularz od razu przechodzi dalej.
      await tester.tap(find.text('Zapisz lewą stronę'));
      await tester.pump();
      expect(find.text('Seria 1 z 1 · prawa strona'), findsOneWidget);
    });
  });

  testWidgets('ponowne kliknięcie RIR usuwa wybór', (tester) async {
    await startWorkout(tester);
    await swipeToNext(tester);
    await tapTooltip(tester, 'RIR 3');
    await tapTooltip(tester, 'RIR 3');
    await saveSet(tester);
    expect(find.text('6 powt.'), findsOneWidget);
  });

  testWidgets('błędne dane pokazują komunikat i nic nie zapisują', (
    tester,
  ) async {
    await startWorkout(tester);
    await swipeToNext(tester);

    await tester.enterText(_field('Powtórzenia'), '');
    await tapText(tester, 'Zapisz serię');
    expect(find.text('Powtórzenia: wpisz liczbę.'), findsOneWidget);

    await tester.enterText(_field('Powtórzenia'), '8');
    await tester.enterText(_field('Ciężar (kg)'), '5000');
    await tapText(tester, 'Zapisz serię');
    expect(find.text('Ciężar: podaj od 0 do 1000 kg.'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
  });

  testWidgets('przyciski + i − zmieniają wartość', (tester) async {
    await startWorkout(tester);
    await swipeToNext(tester);
    await tapTooltip(tester, 'Powtórzenia: więcej');
    await tapTooltip(tester, 'Ciężar (kg): więcej');
    await tapTooltip(tester, 'Ciężar (kg): więcej');
    await saveSet(tester);
    expect(find.text('7 powt. × 22,5 kg'), findsOneWidget);
  });

  testWidgets('serię można cofnąć', (tester) async {
    await startWorkout(tester);
    await swipeToNext(tester);
    await saveSet(tester);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await tapTooltip(tester, 'Cofnij serię');
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
    expect(find.text('Seria 1 z 2'), findsOneWidget);
  });

  testWidgets('ciężar docelowy wylicza serie rozgrzewkowe', (tester) async {
    await startWorkout(tester);
    await swipeToNext(tester);
    expect(find.text('6 powt. · 70% ciężaru docelowego'), findsOneWidget);

    await tester.enterText(_field('Ciężar docelowy'), '60');
    await tester.pump();
    expect(find.text('8 powt. × 20 kg'), findsOneWidget);
    expect(find.text('6 powt. × 42,5 kg'), findsOneWidget);

    // Odhaczenie i ciężar zostają po przejściu do innego ćwiczenia.
    await tapText(tester, '8 powt. × 20 kg');
    await tapText(tester, 'Następne');
    await tapTooltip(tester, 'Poprzednie');
    final boxes = tester.widgetList<Checkbox>(find.byType(Checkbox));
    expect(boxes.map((box) => box.value), [true, false]);

    // Pierwsza seria robocza podpowiada ciężar docelowy.
    await saveSet(tester);
    expect(find.text('6 powt. × 60 kg'), findsOneWidget);
    expect(find.text('Serie rozgrzewkowe'), findsNothing);
  });

  testWidgets('za mały ciężar docelowy pokazuje komunikat', (tester) async {
    await startWorkout(tester);
    await swipeToNext(tester);
    await tester.enterText(_field('Ciężar docelowy'), '15');
    await tester.pump();
    expect(
      find.text('Ciężar docelowy jest mniejszy niż sama sztanga.'),
      findsOneWidget,
    );

    await tester.enterText(_field('Ciężar docelowy'), '50');
    await tester.pump();
    expect(find.textContaining('mniejszy niż sama sztanga'), findsNothing);
    expect(find.text('6 powt. × 35 kg'), findsOneWidget);
  });

  testWidgets('ikona otwiera uwagi i objaśnienie tempa', (tester) async {
    await startWorkout(tester);
    expect(find.byTooltip('Opis ćwiczenia'), findsNothing);

    await swipeToNext(tester);
    await tapTooltip(tester, 'Opis ćwiczenia');
    expect(find.text('Whole foot on the floor'), findsOneWidget);
    expect(find.textContaining('Faza ekscentryczna: 3 s'), findsOneWidget);
  });

  testWidgets('porzucenie treningu z wynikami wymaga potwierdzenia', (
    tester,
  ) async {
    await startWorkout(tester);
    await swipeToNext(tester);
    await saveSet(tester);

    await tapTooltip(tester, 'Zakończ trening');
    expect(find.text('Zapisane serie: 1 z 3.'), findsOneWidget);
    await tapText(tester, 'Wróć do treningu');
    expect(find.text('Squat'), findsOneWidget);

    await tapTooltip(tester, 'Zakończ trening');
    await tapText(tester, 'Porzuć bez zapisu');
    expect(find.text('Plan testowy'), findsOneWidget);
    expect(history.saved, isEmpty);
  });

  testWidgets('trening bez wyników zamyka się bez pytania', (tester) async {
    await startWorkout(tester);
    await tapTooltip(tester, 'Zakończ trening');
    expect(find.text('Plan testowy'), findsOneWidget);
  });

  testWidgets('nieudany zapis można ponowić bez utraty wyników', (
    tester,
  ) async {
    history.failuresLeft = 1;
    await startWorkout(tester);
    await swipeToNext(tester);
    await saveSet(tester);
    await tapTooltip(tester, 'Zakończ trening');
    await tapText(tester, 'Zakończ i zapisz');
    expect(find.text('Brak miejsca na dysku.'), findsOneWidget);

    await tapText(tester, 'Spróbuj ponownie');
    expect(find.text('Wróć do treningów'), findsOneWidget);
    expect(history.saved, hasLength(1));
  });

  testWidgets('superseria prowadzi przez ćwiczenia na zmianę', (tester) async {
    StrengthExercise exercise(String name) => StrengthExercise(
      name: name,
      reps: IntRange.exactly(12),
      sets: 2,
      rest: const Duration(minutes: 1),
      group: 'Shoulder',
    );
    final plan = TrainingPlan(
      id: 'a',
      name: 'Plan',
      workouts: [
        Workout(
          name: 'Krótki trening',
          mainExercises: [exercise('Raise'), exercise('Fly')],
        ),
      ],
    );
    _useScreen(tester, _typicalPhone);
    await tester.pumpWidget(
      PlannerApp(
        plans: FakePlanRepository(),
        samples: FakePlanRepository([plan]),
        history: history,
        clients: FakeClientRepository(),
        settings: SettingsController(FakeSettingsRepository()),
      ),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Plan');
    await tapText(tester, 'Krótki trening');
    await tapText(tester, 'Rozpocznij trening');

    for (final (name, position) in [('Raise', 1), ('Fly', 2), ('Raise', 1)]) {
      expect(find.text(name), findsOneWidget);
      expect(find.text('Shoulder · $position z 2'), findsOneWidget);
      await tester.tap(find.text('Zapisz serię'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Następne w superserii'), findsOneWidget);
      await tester.tap(find.text('Pomiń'));
      await tester.pumpAndSettle();
    }
    await tapText(tester, 'Zapisz serię');
    await tapText(tester, 'Zakończ trening');
    expect(history.saved.single.totalSets, 4);
  });

  testWidgets('lista, podgląd i historia mieszczą się na małym ekranie', (
    tester,
  ) async {
    _useScreen(tester, _smallPhone);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final samples = await tester.runAsync(
      AssetPlanRepository(rootBundle).loadAll,
    );
    await tester.pumpWidget(
      PlannerApp(
        plans: FakePlanRepository(samples!),
        samples: FakePlanRepository(samples),
        history: history,
        clients: FakeClientRepository(),
        settings: SettingsController(FakeSettingsRepository()),
      ),
    );
    await tester.pumpAndSettle();
    for (final workout in samples.expand((plan) => plan.workouts)) {
      await tapText(tester, workout.name);
      expect(find.text('Rozpocznij trening'), findsOneWidget);
      await tapTooltip(tester, 'Wstecz');
    }
    await tapText(tester, 'Postępy');
    expect(
      find.text('Tu pojawią się ukończone treningi i postępy w ćwiczeniach.'),
      findsOneWidget,
    );
  });

  group('ekran w trakcie treningu', () {
    late List<bool> calls;

    setUp(() => calls = []);

    Future<void> listen(WidgetTester tester) async =>
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('planer_treningow/screen'),
          (call) async {
            calls.add(call.arguments as bool);
            return null;
          },
        );

    testWidgets('nie gaśnie, póki trening jest otwarty', (tester) async {
      await listen(tester);
      await startWorkout(tester);
      expect(calls, [true]);
      await tapTooltip(tester, 'Zakończ trening');
      await tester.pumpAndSettle();
      expect(calls, [true, false]);
    });

    testWidgets('gaśnie normalnie po wyłączeniu w ustawieniach', (
      tester,
    ) async {
      await listen(tester);
      _useScreen(tester, _typicalPhone);
      final settings = FakeSettingsRepository()
        ..value = const AppSettings(keepScreenOn: false);
      await tester.pumpWidget(
        PlannerApp(
          plans: FakePlanRepository(),
          samples: FakePlanRepository([shortPlan]),
          history: history,
          clients: FakeClientRepository(),
          settings: await SettingsController.load(settings),
        ),
      );
      await tester.pumpAndSettle();
      await tapText(tester, 'Plan testowy');
      await tapTooltip(tester, 'Rozpocznij: Krótki trening');
      expect(find.text('Arm Circles'), findsOneWidget);
      expect(calls, isEmpty);
    });
  });

  group('przerwany trening', () {
    /// Zapisuje serię, a potem zamyka i otwiera aplikację, jakby telefon
    /// wyłączył ją w tle.
    Future<void> interrupt(
      WidgetTester tester, {
      SettingsController? settings,
    }) async {
      await startWorkout(tester);
      await swipeToNext(tester);
      await tester.enterText(_field('Ciężar (kg)'), '60');
      await saveSet(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        PlannerApp(
          plans: FakePlanRepository(),
          samples: FakePlanRepository([shortPlan]),
          history: history,
          clients: FakeClientRepository(),
          settings: settings ?? SettingsController(FakeSettingsRepository()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Niedokończony trening'), findsOneWidget);
      expect(find.textContaining('Zapisane serie: 1 z 3.'), findsOneWidget);
    }

    testWidgets('można do niego wrócić', (tester) async {
      await interrupt(tester);
      await tapText(tester, 'Wróć do treningu');
      expect(find.text('Squat'), findsOneWidget);
      expect(find.text('Seria 2 z 2'), findsOneWidget);
      expect(find.text('6 powt. × 60 kg'), findsOneWidget);

      // Po ostatniej serii przerwa prowadzi do następnego ćwiczenia.
      await saveSet(tester);
      expect(find.text('Farmers Carry'), findsOneWidget);
      await saveSet(tester);
      await tapText(tester, 'Zakończ trening');
      expect(history.saved.single.totalSets, 3);
      expect(history.unfinishedJson, isNull);
    });

    testWidgets('przycisk „wstecz” nie omija pytania', (tester) async {
      await interrupt(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Niedokończony trening'), findsOneWidget);
    });

    testWidgets('można go zakończyć bez powrotu', (tester) async {
      await interrupt(tester);
      await tapText(tester, 'Zakończ i zapisz');
      expect(find.text('Trening ukończony'), findsOneWidget);
      expect(history.saved.single.totalSets, 1);
      expect(history.unfinishedJson, isNull);
    });

    testWidgets('podsumowanie przetrwa zmianę ustawień', (tester) async {
      final settings = SettingsController(FakeSettingsRepository());
      await interrupt(tester, settings: settings);
      await tapText(tester, 'Zakończ i zapisz');

      // Np. lżejszy tydzień z przycisku pod sygnałem albo zmiana motywu.
      await settings.change(
        settings.current.withLighterWeekFrom(DateTime(2026, 12, 21)),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Trening ukończony'), findsOneWidget);
      expect(history.saved, hasLength(1));
    });

    testWidgets('można go porzucić', (tester) async {
      await interrupt(tester);
      await tapText(tester, 'Porzuć bez zapisu');
      expect(find.text('Niedokończony trening'), findsNothing);
      expect(history.unfinishedJson, isNull);
      expect(history.saved, isEmpty);
    });

    testWidgets('nieczytelny zapis nie blokuje aplikacji', (tester) async {
      history.unfinishedJson = {'workout': 'zepsuty'};
      await tester.pumpWidget(
        PlannerApp(
          plans: FakePlanRepository(),
          samples: FakePlanRepository([shortPlan]),
          history: history,
          clients: FakeClientRepository(),
          settings: SettingsController(FakeSettingsRepository()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Nie udało się wczytać przerwanego treningu'),
        findsOneWidget,
      );
      expect(history.unfinishedJson, isNull);
    });
  });

  testWidgets('zapis trwa tylko, póki są serie', (tester) async {
    await startWorkout(tester);
    await swipeToNext(tester);
    expect(history.unfinishedJson, isNull);
    await saveSet(tester);
    expect(history.unfinishedJson, isNotNull);
    await tapTooltip(tester, 'Cofnij serię');
    expect(history.unfinishedJson, isNull);

    await saveSet(tester);
    await tapTooltip(tester, 'Zakończ trening');
    await tapText(tester, 'Porzuć bez zapisu');
    expect(history.unfinishedJson, isNull);
  });

  group('masa ciała', () {
    final dipPlan = TrainingPlan(
      id: 'dipy',
      name: 'Plan z dipami',
      workouts: [
        Workout(
          name: 'Dipy',
          mainExercises: [
            StrengthExercise(
              name: 'Dip',
              reps: IntRange(5, 8),
              sets: 2,
              tracksWeight: true,
              usesBodyweight: true,
            ),
          ],
        ),
      ],
    );

    Future<void> startDips(WidgetTester tester) async {
      _useScreen(tester, _typicalPhone);
      await tester.pumpWidget(
        PlannerApp(
          plans: FakePlanRepository(),
          samples: FakePlanRepository([dipPlan]),
          history: history,
          clients: FakeClientRepository(),
          settings: SettingsController(FakeSettingsRepository()),
        ),
      );
      await tester.pumpAndSettle();
      await tapText(tester, 'Plan z dipami');
      await tapTooltip(tester, 'Rozpocznij: Dipy');
    }

    Finder bodyField() => _field('Masa ciała (kg)');

    testWidgets('za pierwszym razem trzeba ją wpisać albo wrócić', (
      tester,
    ) async {
      await startDips(tester);
      expect(find.text('Masa ciała'), findsOneWidget);
      final start = find.widgetWithText(FilledButton, 'Zacznij trening');
      expect(tester.widget<FilledButton>(start).onPressed, isNull);

      await tester.enterText(bodyField(), '5');
      await tester.pump();
      expect(find.text('Masa ciała: podaj od 20 do 400 kg.'), findsOneWidget);

      await tapText(tester, 'Wróć');
      expect(find.byType(SessionScreen), findsNothing);
    });

    testWidgets('wpisana masa trafia do treningu i historii', (tester) async {
      await startDips(tester);
      await tester.enterText(bodyField(), '80,5');
      await tester.pump();
      await tapText(tester, 'Zacznij trening');

      expect(find.text('Masa ciała: 80,5 kg'), findsOneWidget);
      expect(_field('Obciążenie (kg)'), findsOneWidget);
      await tester.enterText(_field('Powtórzenia'), '8');
      await tester.enterText(_field('Obciążenie (kg)'), '10');
      await saveSet(tester);

      // Masę można poprawić w trakcie treningu.
      await tapText(tester, 'Zmień');
      await tester.enterText(bodyField(), '81');
      await tester.pump();
      await tapText(tester, 'Zapisz');
      expect(find.text('Masa ciała: 81 kg'), findsOneWidget);

      await tapTooltip(tester, 'Zakończ trening');
      await tapText(tester, 'Zakończ i zapisz');
      expect(history.saved.single.bodyWeightKg, 81);
    });

    testWidgets('podpowiada ostatnią masę, a zamknięcie okna ją przyjmuje', (
      tester,
    ) async {
      final lastWeek = _daysAgo(7);
      history.saved.add(
        CompletedWorkout(
          workoutName: 'Dipy',
          startedAt: lastWeek,
          finishedAt: lastWeek.add(const Duration(hours: 1)),
          bodyWeightKg: 79,
          logs: [
            ExerciseLog(
              exerciseName: 'Dip',
              results: [SetResult(measure: Measure.reps, value: 8)],
            ),
          ],
        ),
      );
      await startDips(tester);
      expect(tester.widget<TextField>(bodyField()).controller!.text, '79');
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
      expect(find.text('Masa ciała: 79 kg'), findsOneWidget);
    });

    testWidgets('trening bez ćwiczeń z masą ciała o nią nie pyta', (
      tester,
    ) async {
      await startWorkout(tester);
      expect(find.text('Zacznij trening'), findsNothing);
    });
  });

  group('postępy', () {
    CompletedWorkout squatDay(DateTime day, double kg, {int reps = 8}) =>
        CompletedWorkout(
          workoutName: 'Krótki trening',
          startedAt: day,
          finishedAt: day.add(const Duration(hours: 1)),
          logs: [
            ExerciseLog(
              exerciseName: 'Squat',
              exercise: shortWorkout.steps[1].exercise,
              results: [
                SetResult(
                  measure: Measure.reps,
                  value: reps,
                  weightKg: kg,
                  reserve: 2,
                ),
              ],
            ),
          ],
        );

    Future<void> openProgress(
      WidgetTester tester, {
      AppSettings settings = const AppSettings(),
    }) async {
      _useScreen(tester, _typicalPhone);
      await tester.pumpWidget(
        PlannerApp(
          plans: FakePlanRepository(),
          samples: FakePlanRepository([shortPlan]),
          history: history,
          clients: FakeClientRepository(),
          settings: SettingsController(FakeSettingsRepository(), settings),
        ),
      );
      await tester.pumpAndSettle();
      await tapText(tester, 'Postępy');
    }

    testWidgets('ćwiczenie ma wykres i listę treningów', (tester) async {
      history.saved
        ..add(squatDay(DateTime(2026, 12, 5, 18), 60))
        ..add(squatDay(DateTime(2026, 12, 12, 18), 62.5));
      await openProgress(tester);
      await tapText(tester, 'Ćwiczenia');
      expect(find.textContaining('do\u00A062,5\u00A0kg'), findsOneWidget);
      expect(find.textContaining('2\u00A0treningi'), findsOneWidget);

      await tapText(tester, 'Squat');
      expect(find.byType(ProgressChart), findsOneWidget);
      // Dotknięcie punktu rysuje podpowiedź na wykresie.
      await tester.tap(find.byType(ProgressChart));
      await tester.pump();
      expect(find.text('62,5 kg'), findsNWidgets(2));
      expect(find.text('Plan: 2 × 6–8 powt.'), findsNWidgets(2));

      await tapText(tester, 'Szacowany 1RM');
      // 62,5 kg × (1 + (8 + 2) / 30) ≈ 83,3 kg.
      expect(find.text('83,3 kg'), findsNWidgets(2));
      expect(find.textContaining('Wzór Epleya'), findsOneWidget);
    });

    /// Sześć treningów co 3–4 dni na zmianę: 5 i 10 powtórzeń z RIR 2.
    void addMixedBlock() {
      for (var index = 0; index < 6; index++) {
        final heavy = index.isEven;
        history.saved.add(
          squatDay(
            DateTime(2026, 11, 2, 18).add(Duration(days: index * 7 ~/ 2)),
            heavy ? 100 : 85,
            reps: heavy ? 5 : 10,
          ),
        );
      }
    }

    testWidgets('model eksperymentalny pokazuje przedział i krzywą', (
      tester,
    ) async {
      addMixedBlock();
      await openProgress(
        tester,
        settings: const AppSettings(
          estimateMethod: EstimateMethod.experimental,
        ),
      );
      await tapText(tester, 'Ćwiczenia');
      await tapText(tester, 'Squat');
      await tapText(tester, 'Szacowany 1RM');

      expect(find.text('Przedział 80%'), findsOneWidget);
      expect(
        find.textContaining('z treningów o różnych ciężarach'),
        findsOneWidget,
      );
      expect(find.textContaining('dolicza +1 powt.'), findsOneWidget);
      expect(find.textContaining('Wzór Epleya'), findsNothing);
      await tester.scrollUntilVisible(
        find.textContaining('Trafność modeli'),
        80,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Trafność modeli w tym ćwiczeniu'), findsOneWidget);
    });

    testWidgets('porównanie modeli jest też nad listą ćwiczeń', (tester) async {
      addMixedBlock();
      await openProgress(tester);
      await tapText(tester, 'Ćwiczenia');

      expect(
        find.text('Trafność modeli we wszystkich ćwiczeniach'),
        findsOneWidget,
      );
      expect(find.textContaining('Średni błąd z 5 treningów'), findsOneWidget);
    });

    testWidgets('masa ciała ma własny wykres', (tester) async {
      CompletedWorkout day(DateTime date, double body) => CompletedWorkout(
        workoutName: 'Dipy',
        startedAt: date,
        finishedAt: date.add(const Duration(hours: 1)),
        bodyWeightKg: body,
        logs: [
          ExerciseLog(
            exerciseName: 'Dip',
            results: [SetResult(measure: Measure.reps, value: 8)],
          ),
        ],
      );
      history.saved
        ..add(day(DateTime(2026, 12, 5, 18), 81))
        ..add(day(DateTime(2026, 12, 12, 18), 80));
      await openProgress(tester);
      await tapText(tester, 'Masa ciała');
      expect(find.byType(ProgressChart), findsOneWidget);
      expect(find.text('80 kg'), findsNWidgets(2));
      expect(find.text('−1 kg'), findsOneWidget);
    });

    testWidgets('bez wpisów masy ciała jest objaśnienie', (tester) async {
      history.saved.add(squatDay(DateTime(2026, 12, 12, 18), 60));
      await openProgress(tester);
      await tapText(tester, 'Masa ciała');
      expect(find.textContaining('Masę ciała wpisuje się'), findsOneWidget);
    });

    testWidgets('z zapisanego treningu można przejść do ćwiczenia', (
      tester,
    ) async {
      history.saved.add(squatDay(DateTime(2026, 12, 12, 18), 60));
      await openProgress(tester);
      await tapText(tester, 'Krótki trening');
      await tapText(tester, 'Squat');
      expect(find.byType(ProgressChart), findsOneWidget);
    });

    testWidgets('trening można usunąć po potwierdzeniu', (tester) async {
      history.saved.add(squatDay(DateTime(2026, 12, 12, 18), 60));
      await openProgress(tester);
      await tapText(tester, 'Krótki trening');
      await tapText(tester, 'Usuń trening');
      await tapText(tester, 'Anuluj');
      expect(history.saved, hasLength(1));

      await tapText(tester, 'Usuń trening');
      expect(find.text('Usunąć trening?'), findsOneWidget);
      await tapText(tester, 'Usuń');
      expect(history.saved, isEmpty);
      expect(
        find.text('Tu pojawią się ukończone treningi i postępy w ćwiczeniach.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('pusta historia ma objaśnienie', (tester) async {
    await tester.pumpWidget(
      PlannerApp(
        plans: FakePlanRepository(),
        samples: FakePlanRepository([shortPlan]),
        history: history,
        clients: FakeClientRepository(),
        settings: SettingsController(FakeSettingsRepository()),
      ),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Postępy');
    expect(
      find.text('Tu pojawią się ukończone treningi i postępy w ćwiczeniach.'),
      findsOneWidget,
    );
  });

  testWidgets('na wąskim ekranie w polu mieści się ciężar z ułamkiem', (
    tester,
  ) async {
    await startWorkout(tester, screen: _smallPhone);
    await swipeToNext(tester);

    // Pole samo przewija zbyt długi tekst, więc nie zgłosi przepełnienia.
    expect(
      tester.getSize(_field('Ciężar (kg)')).width,
      greaterThanOrEqualTo(88),
    );
  });

  testWidgets('wbudowane plany mieszczą się na małym ekranie', (tester) async {
    _useScreen(tester, _smallPhone);
    // Tekst powiększony w ustawieniach telefonu.
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final plans = await tester.runAsync(
      AssetPlanRepository(rootBundle).loadAll,
    );
    for (final workout in plans!.expand((TrainingPlan plan) => plan.workouts)) {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildTheme(AppStyle.black),
          home: SessionScreen(
            session: WorkoutSession(
              workout: workout,
              startedAt: DateTime(2026),
            ),
            history: history,
          ),
        ),
      );
      // Przepełnienie układu zgłasza wyjątek, który kończy test błędem.
      for (var step = 1; step < workout.steps.length; step++) {
        await tester.tap(find.text('Następne'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Zakończ trening'), findsOneWidget);
    }
  });
}

/// Wieczór [days] dni temu. Podpowiedzi zależą od przerwy od ostatniego
/// treningu, więc historia w testach nie może mieć stałej daty.
DateTime _daysAgo(int days) {
  final now = clock.now();
  return DateTime(now.year, now.month, now.day - days, 18);
}
