import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/endurance_equipment.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/settings_controller.dart';

import '../endurance.dart';
import 'fakes.dart';

const _table = '''
Incline Treadmill VO2max Warm-up (shared for all weeks):
6 minutes Z2 pace →
2 minutes Z4 pace
Cooldown (shared for all weeks):
8 minutes Z1 pace
Week 1: 6 x 120s, 120s recovery (Z1 pace)
Week 2: 8 x 120s, 150s recovery (Z1 pace)
Week 5: 4 x 240s, 180s recovery (Z1 pace)
Incline set at 18% - adjust pace accordingly.
Cues:
- First two intervals should feel moderately
demanding.
''';

TrainingPlan _plan(List<Exercise> exercises, {int? weeks}) => TrainingPlan(
  id: 'moj',
  name: 'Mój plan',
  blocks: [
    PlanBlock(
      weeks: weeks,
      workouts: [Workout(name: 'Bieganie', mainExercises: exercises)],
    ),
  ],
);

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

void main() {
  late FakePlanRepository plans;
  late FakeHistoryRepository history;
  late AppSettings settings;
  late FakeSettingsRepository savedSettings;
  late Size screen;

  setUp(() {
    screen = const Size(412, 1000);
    history = FakeHistoryRepository();
    settings = const AppSettings();
  });

  Future<void> openApp(
    WidgetTester tester, {
    TrainingPlan? plan,
    FakeClientRepository? clients,
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    plans = FakePlanRepository([?plan]);
    savedSettings = FakeSettingsRepository();
    await tester.pumpWidget(
      PlannerApp(
        plans: plans,
        samples: FakePlanRepository(),
        history: history,
        clients: clients ?? FakeClientRepository(),
        settings: SettingsController(savedSettings, settings),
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

  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text));

  Future<void> tapTooltip(WidgetTester tester, String text) =>
      tap(tester, find.byTooltip(text));

  Future<void> enter(WidgetTester tester, String label, String text) async {
    await tester.ensureVisible(_field(label));
    await tester.enterText(_field(label), text);
    await tester.pumpAndSettle();
  }

  group('kreator', () {
    Future<EnduranceExercise> saved() async =>
        (await plans.loadAll()).single.workouts.single
                .exercisesIn(WorkoutPhase.main)
                .single
            as EnduranceExercise;

    Future<void> openForm(WidgetTester tester, {int? weeks}) async {
      await openApp(tester, plan: _plan(const [], weeks: weeks));
      await tapTooltip(tester, 'Edytuj: Mój plan');
      if (weeks != null) await tapText(tester, 'Blok 1');
      await tapText(tester, 'Bieganie');
      await tapText(tester, 'Część główna (0)');
      await tapText(tester, 'Dodaj trening wytrzymałościowy');
    }

    testWidgets('protokół wpisuje się w zapisie z planu', (tester) async {
      await openForm(tester);
      await enter(tester, 'Nazwa ćwiczenia', 'Interwały');
      await tapText(tester, 'Wioślarz');
      expect(_field('Nachylenie w % (opcjonalnie)'), findsNothing);
      await enter(tester, 'Rozgrzewka (opcjonalnie)', '5 min Z2 -> 1 min Z4');
      await enter(tester, 'Część główna', '4 x 500 m, 2 min przerwy');
      await enter(tester, 'Rozchodzenie (opcjonalnie)', '5 min Z1');
      // Podgląd liczy cały trening.
      expect(find.text('razem 17 min + 2 km'), findsOneWidget);
      await enter(tester, 'Wskazówki (opcjonalnie)', '- Równe tempo.');
      await tapText(tester, 'Zapisz');

      final exercise = await saved();
      expect(exercise.equipment, EnduranceEquipment.rower);
      expect(exercise.goal, '4 × 500 m, przerwa 2 min');
      expect(exercise.protocol.warmUp, hasLength(2));
      expect(exercise.notes, ['Równe tempo.']);
      expect(find.textContaining('4 × 500 m, przerwa 2 min'), findsOneWidget);
      expect(find.text('Wioślarz'), findsOneWidget);
    });

    testWidgets('tabela z PDF rozchodzi się po polach', (tester) async {
      await openForm(tester, weeks: 4);
      await tapText(tester, 'Wklej protokół z PDF');
      final dialog = find.byType(AlertDialog);
      final field = find.descendant(
        of: dialog,
        matching: find.byType(TextField),
      );
      await tester.enterText(field, 'Incline Treadmill');
      await tapText(tester, 'Wczytaj');
      expect(
        find.textContaining('Nie widzę tu części głównej'),
        findsOneWidget,
      );
      await tester.enterText(field, _table);
      await tapText(tester, 'Wczytaj');
      expect(dialog, findsNothing);
      expect(find.text('Od tygodnia 1 · razem 38 min'), findsOneWidget);
      expect(find.text('Od tygodnia 2 · razem 49 min 30 s'), findsOneWidget);
      expect(
        find.text('Tygodnie spoza tego bloku się nie zapiszą: 5.'),
        findsOneWidget,
      );
      await tapText(tester, 'Zapisz');

      final exercise = await saved();
      expect(exercise.name, 'VO2max');
      expect(exercise.equipment, EnduranceEquipment.treadmill);
      expect(exercise.incline, 18);
      expect(exercise.goal, '6 × 2 min, przerwa 2 min Z1');
      expect(exercise.inWeek(4).goal, '8 × 2 min, przerwa 2 min 30 s Z1');
      expect(exercise.notes, [
        'Adjust pace accordingly.',
        'First two intervals should feel moderately demanding.',
      ]);

      // Zapisane ćwiczenie wraca do pól w tej samej postaci.
      await tapText(tester, 'VO2max');
      expect(
        find.text(
          'Tydzień 1: 6 × 2 min, przerwa 2 min Z1\n'
          'Tydzień 2–4: 8 × 2 min, przerwa 2 min 30 s Z1',
        ),
        findsOneWidget,
      );
      await tapText(tester, 'Zapisz');
      expect((await saved()).inWeek(3).goal, exercise.inWeek(3).goal);
    });

    testWidgets('wklejony protokół bez rozgrzewki zostawia wpisaną', (
      tester,
    ) async {
      await openForm(tester);
      await enter(tester, 'Rozgrzewka (opcjonalnie)', '5 min Z2');
      await tapText(tester, 'Wklej protokół z PDF');
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'AirBike: 4 x 4 min, 3 min Z1',
      );
      await tapText(tester, 'Wczytaj');
      expect(find.text('razem 30 min'), findsOneWidget);
    });

    testWidgets('błąd jest przy polu, a protokół się nie zapisuje', (
      tester,
    ) async {
      await openForm(tester);
      await enter(tester, 'Nazwa ćwiczenia', 'Test');
      await enter(tester, 'Część główna', '6 x szybko');
      await tapText(tester, 'Inny');
      await tapText(tester, 'Zapisz');
      expect(find.textContaining('Nie widzę długości odcinka'), findsOneWidget);
      expect(find.text('Wpisz nazwę sprzętu.'), findsOneWidget);
      await enter(tester, 'Nazwa sprzętu', 'Orbitrek');
      await enter(tester, 'Część główna', 'Tydzień 1: 20 min Z2');
      await tapText(tester, 'Zapisz');
      expect(
        find.textContaining('Ten plan nie jest podzielony na tygodnie'),
        findsOneWidget,
      );
      await enter(tester, 'Część główna', '20 min Z2');
      await tapText(tester, 'Zapisz');
      expect((await saved()).equipmentLabel, 'Orbitrek');
    });

    testWidgets('niezapisany protokół nie ginie bez pytania', (tester) async {
      await openForm(tester);
      await enter(tester, 'Część główna', '20 min Z2');
      await tapTooltip(tester, 'Zamknij bez zapisu');
      expect(find.text('Odrzucić zmiany?'), findsOneWidget);
      await tapText(tester, 'Wróć do edycji');
      expect(_field('Część główna'), findsOneWidget);
      await tapTooltip(tester, 'Zamknij bez zapisu');
      await tapText(tester, 'Odrzuć');
      expect(_field('Część główna'), findsNothing);
    });

    testWidgets('protokołu nie da się połączyć w superserię', (tester) async {
      await openApp(
        tester,
        plan: _plan([
          StrengthExercise(name: 'Squat', reps: IntRange.exactly(5)),
          endurance('10 min'),
        ]),
      );
      await tapTooltip(tester, 'Edytuj: Mój plan');
      await tapText(tester, 'Bieganie');
      await tapText(tester, 'Część główna (2)');
      await tapTooltip(tester, 'Więcej: Squat');
      expect(find.text('Powiel'), findsOneWidget);
      expect(find.text('Połącz z następnym w superserię'), findsNothing);
    });
  });
}
