import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/json_store.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/ui/app.dart';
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
  tests: [
    TestDay(date: testDate, exercises: [tested]),
  ],
);

void main() {
  late FakeHistoryRepository history;
  final today = DateTime(2026, 12, 21, 12);

  setUp(() => history = FakeHistoryRepository());

  Future<void> open(WidgetTester tester, FakePlanRepository plans) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlannerApp(
        plans: plans,
        samples: FakePlanRepository(),
        history: history,
        settings: SettingsController(FakeSettingsRepository()),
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
        expect(find.textContaining('2 × 5–8 powt.'), findsOneWidget);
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
}
