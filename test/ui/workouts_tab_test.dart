import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/json_store.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/session_screen.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';

import 'fakes.dart';

StrengthExercise _exercise(
  String name, {
  int sets = 2,
  bool usesBodyweight = false,
}) => StrengthExercise(
  name: name,
  reps: IntRange(5, 8),
  sets: sets,
  tracksWeight: true,
  usesBodyweight: usesBodyweight,
  reserveTargets: const [2],
);

/// Plan z jednym treningiem „Trening A” i testem ćwiczenia [tested].
TrainingPlan _plan(
  StrengthExercise exercise, {
  required DateTime testDate,
  required TestedExercise tested,
}) => TrainingPlan(
  id: 'a',
  name: 'P',
  workouts: [
    Workout(name: 'Trening A', mainExercises: [exercise]),
  ],
  fixedTests: [
    TestDay(date: testDate, exercises: [tested]),
  ],
);

/// Historia, która odpowiada dopiero po [answer].
class _SlowHistory extends FakeHistoryRepository {
  final answer = Completer<void>();

  @override
  Future<List<CompletedWorkout>> loadAll() async {
    await answer.future;
    return super.loadAll();
  }
}

void main() {
  late FakeHistoryRepository history;
  late AppSettings settings;
  final today = DateTime(2026, 12, 21, 12);

  setUp(() {
    history = FakeHistoryRepository();
    settings = const AppSettings();
  });

  Future<void> open(WidgetTester tester, FakePlanRepository plans) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlannerApp(
        plans: plans,
        samples: FakePlanRepository(),
        history: history,
        clients: FakeClientRepository(),
        settings: SettingsController(FakeSettingsRepository(), settings),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder weightField() => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is NumberField && widget.label == 'Ciężar (kg)',
    ),
    matching: find.byType(TextField),
  );

  final oneRepMax = TestedExercise(name: 'OHP', kind: TestKind.oneRepMax);

  group('aplikacja otwarta przez noc', () {
    // Test 29 grudnia, więc 7-dniowy taper zaczyna się 22 grudnia.
    final plan = _plan(
      _exercise('OHP', sets: 4),
      testDate: DateTime(2026, 12, 29),
      tested: oneRepMax,
    );

    testWidgets('po powrocie rano zna nowy dzień', (tester) async {
      var now = DateTime(2026, 12, 21, 21);
      await withClock(Clock(() => now), () async {
        await open(tester, FakePlanRepository([plan]));
        expect(find.textContaining('za 8 dni'), findsOneWidget);
        expect(find.textContaining('Trwa taper'), findsNothing);

        now = DateTime(2026, 12, 22, 9);
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pumpAndSettle();
        expect(find.textContaining('za 7 dni'), findsOneWidget);
        expect(find.textContaining('Trwa taper'), findsOneWidget);
      });
    });

    testWidgets('o północy odświeża się sama', (tester) async {
      var now = DateTime(2026, 12, 21, 23, 59);
      await withClock(Clock(() => now), () async {
        await open(tester, FakePlanRepository([plan]));
        now = DateTime(2026, 12, 22, 0, 0, 2);
        await tester.pump(const Duration(minutes: 1, seconds: 2));
        await tester.pump();
        expect(find.textContaining('Trwa taper'), findsOneWidget);
      });
    });

    testWidgets('trening liczy taper w chwili rozpoczęcia', (tester) async {
      var now = DateTime(2026, 12, 21, 21);
      await withClock(Clock(() => now), () async {
        await open(tester, FakePlanRepository([plan]));
        // Bez żadnego zdarzenia, które odświeżyłoby listę.
        now = DateTime(2026, 12, 22, 9);
        await tap(tester, find.byTooltip('Rozpocznij: Trening A'));
        expect(find.textContaining(keepUnits('2 × 5–8 powt.')), findsOneWidget);
      });
    });
  });

  testWidgets('lista zostaje w miejscu po edycji planu', (tester) async {
    await open(
      tester,
      FakePlanRepository([
        for (var plan = 0; plan < 4; plan++)
          TrainingPlan(
            id: 'p$plan',
            name: 'Plan $plan',
            workouts: [
              for (var index = 0; index < 4; index++)
                Workout(
                  name: 'Trening $plan$index',
                  mainExercises: [_exercise('OHP')],
                ),
            ],
          ),
      ]),
    );
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.byTooltip('Edytuj: Plan 3'),
      300,
      scrollable: list,
    );
    await tester.pumpAndSettle();
    double position() => tester.state<ScrollableState>(list).position.pixels;
    final before = position();
    expect(before, greaterThan(500));

    await tester.tap(find.byTooltip('Edytuj: Plan 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Wstecz'));
    await tester.pumpAndSettle();
    expect(position(), before);
  });

  testWidgets('uszkodzony plan jest widoczny i da się go usunąć', (
    tester,
  ) async {
    final plans = FakePlanRepository([shortPlan]);
    plans.damaged.add(
      const DamagedEntry('zly', StorageException('Plik jest uszkodzony.')),
    );
    await open(tester, plans);
    expect(find.text('Uszkodzone dane'), findsOneWidget);
    expect(find.textContaining('1 plan.'), findsOneWidget);
    // Zdrowy plan działa obok.
    expect(find.byTooltip('Edytuj: Plan testowy'), findsOneWidget);

    await tap(tester, find.text('Usuń'));
    await tap(tester, find.text('Usuń').last);
    expect(plans.damaged, isEmpty);
    expect(find.text('Uszkodzone dane'), findsNothing);
  });

  group('karta testu', () {
    testWidgets('po treningu liczy prognozę od nowa', (tester) async {
      await withClock(Clock.fixed(today), () async {
        await open(
          tester,
          FakePlanRepository([
            _plan(
              _exercise('OHP', sets: 1),
              testDate: DateTime(2027, 2, 21),
              tested: oneRepMax,
            ),
          ]),
        );
        expect(find.textContaining('za mało treningów'), findsOneWidget);
        await tap(tester, find.byTooltip('Rozpocznij: Trening A'));
        await tester.enterText(weightField(), '60');
        await tap(tester, find.text('Zapisz serię'));
        await tap(tester, find.text('Zakończ trening'));
        await tap(tester, find.text('Wróć do treningów'));
        expect(find.textContaining('za mało treningów'), findsNothing);
        expect(find.textContaining('OHP · 1RM: '), findsOneWidget);
      });
    });

    testWidgets('mówi, że ćwiczenia z testu nie ma już w planie', (
      tester,
    ) async {
      await withClock(Clock.fixed(today), () async {
        await open(
          tester,
          FakePlanRepository([
            _plan(
              _exercise('Overhead Press'),
              testDate: today,
              tested: oneRepMax,
            ),
          ]),
        );
        expect(find.textContaining('nie ma go w planie'), findsOneWidget);
        expect(find.textContaining('Popraw datę testu'), findsOneWidget);
        expect(find.text('Rozpocznij test'), findsNothing);
      });
    });

    testWidgets('AMRAP w kilogramach wpisuje ciężar także bez historii', (
      tester,
    ) async {
      await withClock(Clock.fixed(today), () async {
        await open(
          tester,
          FakePlanRepository([
            _plan(
              _exercise('OHP'),
              testDate: today,
              tested: TestedExercise(
                name: 'ohp',
                kind: TestKind.amrap,
                load: TestLoad.parse('80'),
              ),
            ),
          ]),
        );
        await tap(tester, find.text('Rozpocznij test'));
        expect(find.byType(SessionScreen), findsOneWidget);
        expect(tester.widget<TextField>(weightField()).controller!.text, '80');
        expect(find.textContaining('1 × maks. powt.'), findsOneWidget);
      });
    });
  });

  group('ulga po przerwie', () {
    final squat = StrengthExercise(
      name: 'Squat',
      reps: IntRange(6, 8),
      sets: 3,
      tracksWeight: true,
      reserveTargets: const [2],
    );
    final plan = TrainingPlan(
      id: 'a',
      name: 'P',
      workouts: [
        Workout(name: 'Trening A', mainExercises: [squat]),
      ],
    );

    /// Jedyny trening przed przerwą: 3 × 8 na 100 kg, [daysAgo] dni temu.
    void trainBefore(int daysAgo) {
      final start = DateTime(today.year, today.month, today.day - daysAgo, 12);
      history.saved.add(
        CompletedWorkout(
          workoutName: 'Trening A',
          startedAt: start,
          finishedAt: start.add(const Duration(hours: 1)),
          logs: [
            ExerciseLog(
              exerciseName: 'Squat',
              exercise: squat,
              results: [
                for (var set = 0; set < 3; set++)
                  SetResult(
                    measure: Measure.reps,
                    value: 8,
                    weightKg: 100,
                    reserve: 2,
                  ),
              ],
            ),
          ],
        ),
      );
    }

    String weight(WidgetTester tester) =>
        tester.widget<TextField>(weightField()).controller!.text;

    /// Zapisuje serię z RIR 4 i kończy trening.
    Future<void> trainEasily(WidgetTester tester) async {
      await tap(tester, find.byTooltip('RIR 4'));
      await tap(tester, find.text('Zapisz serię'));
      // Zapas większy niż w planie jest tu spodziewany: bez propozycji.
      expect(find.byTooltip('Bez zmian'), findsNothing);
      await tap(tester, find.byTooltip('Zakończ trening'));
      await tap(tester, find.text('Zakończ i zapisz'));
    }

    testWidgets('maleje z tygodnia na tydzień', (tester) async {
      trainBefore(43);
      var now = today;
      await withClock(Clock(() => now), () async {
        await open(tester, FakePlanRepository([plan]));
        await tap(tester, find.text('Trening A'));
        expect(find.text('Powrót po przerwie: −17,5%'), findsOneWidget);
        expect(find.textContaining('Tydzień 1 z 4'), findsOneWidget);
        expect(find.textContaining('mniej serii'), findsOneWidget);
        expect(find.text(keepUnits('2 × 6–8 powt.')), findsOneWidget);
        await tap(tester, find.text('Rozpocznij trening'));
        expect(find.text('Seria 1 z 2'), findsOneWidget);
        expect(weight(tester), '82,5');
        expect(find.textContaining('Przed przerwą (8 lis)'), findsOneWidget);
        await trainEasily(tester);
        expect(history.saved.last.logs.single.relief, closeTo(0.175, 1e-9));
        expect(find.textContaining('potem −7,5% i −2,5%'), findsOneWidget);
        await tap(tester, find.text('Wróć do treningów'));

        now = today.add(const Duration(days: 7));
        await tap(tester, find.byTooltip('Rozpocznij: Trening A'));
        expect(weight(tester), '87,5');
        expect(find.text('Seria 1 z 3'), findsOneWidget);
        expect(find.textContaining('(tydzień 2 z 4)'), findsOneWidget);
      });
    });

    testWidgets('plan od trenera ma niższe ciężary, ale te same serie', (
      tester,
    ) async {
      trainBefore(43);
      await withClock(Clock.fixed(today), () async {
        final received = plan.receivedFrom(
          PlanSource(originId: 'x', sharedAt: DateTime(2026, 10)),
          id: 'a',
        );
        await open(tester, FakePlanRepository([received]));
        await tap(tester, find.byTooltip('Rozpocznij: Trening A'));
        expect(weight(tester), '82,5');
        expect(find.text('Seria 1 z 3'), findsOneWidget);
        expect(find.textContaining('mniej serii'), findsNothing);
      });
    });

    testWidgets('podwójne dotknięcie otwiera jeden trening', (tester) async {
      final slow = history = _SlowHistory();
      await open(tester, FakePlanRepository([plan]));
      final start = find.byTooltip('Rozpocznij: Trening A');
      await tester.tap(start);
      await tester.pump();
      await tester.tap(start);
      await tester.pump();
      slow.answer.complete();
      await tester.pumpAndSettle();
      expect(find.byType(SessionScreen, skipOffstage: false), findsOneWidget);
    });

    testWidgets('trening rusza, gdy historia nie odpowiada', (tester) async {
      final slow = history = _SlowHistory();
      await open(tester, FakePlanRepository([plan]));
      await tester.tap(find.byTooltip('Rozpocznij: Trening A'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.byType(SessionScreen), findsOneWidget);
      slow.answer.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('nie działa z wyłączoną podpowiedzią ciężaru', (tester) async {
      trainBefore(43);
      await withClock(Clock.fixed(today), () async {
        settings = const AppSettings().withSuggestsWeights(false);
        await open(tester, FakePlanRepository([plan]));
        await tap(tester, find.text('Trening A'));
        expect(find.textContaining('Powrót po przerwie'), findsNothing);
        await tap(tester, find.text('Rozpocznij trening'));
        // Prosty skok, bo poprzednio wszystkie serie były na górze zakresu.
        expect(weight(tester), '102,5');
      });
    });
  });
}
