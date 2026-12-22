import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';
import 'package:planer_treningow/ui/session_screen.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';
import 'package:planer_treningow/ui/widgets/rest_view.dart';

import 'fakes.dart';

StrengthExercise _exercise(
  String name, {
  int sets = 2,
  bool usesBodyweight = false,
  RampUp? rampUp,
}) => StrengthExercise(
  name: name,
  reps: IntRange(5, 8),
  sets: sets,
  tracksWeight: true,
  usesBodyweight: usesBodyweight,
  rampUp: rampUp,
  reserveTargets: const [2],
);

WorkoutSession _session(List<Exercise> exercises, {DateTime? startedAt}) =>
    WorkoutSession(
      workout: Workout(name: 'W', mainExercises: exercises),
      startedAt: startedAt ?? DateTime(2026, 12, 21, 12),
    );

SetResult _set(int reps, double? kg) =>
    SetResult(measure: Measure.reps, value: reps, weightKg: kg);

void main() {
  late FakeHistoryRepository history;

  setUp(() => history = FakeHistoryRepository());

  Future<void> open(WidgetTester tester, WorkoutSession session) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SessionScreen(session: session, history: history),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is NumberField && widget.label == label,
    ),
    matching: find.byType(TextField),
  );

  String textIn(WidgetTester tester, String label) =>
      tester.widget<TextField>(field(label)).controller!.text;

  /// Przesuwa ćwiczenia bez czekania na koniec animacji, bo odliczanie
  /// nigdy się nie uspokaja.
  Future<void> swipe(WidgetTester tester, {required bool forward}) async {
    await tester.fling(
      find.byType(PageView),
      Offset(forward ? -400 : 400, 0),
      1000,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  group('przesunięcie do innego ćwiczenia i z powrotem', () {
    testWidgets('zachowuje liczby ustawione przyciskami', (tester) async {
      await open(tester, _session([_exercise('Squat'), _exercise('Row')]));
      await tester.tap(find.byTooltip('Ciężar (kg): więcej'));
      await tester.tap(find.byTooltip('Ciężar (kg): więcej'));
      await tester.pump();
      expect(textIn(tester, 'Ciężar (kg)'), '22,5');

      await swipe(tester, forward: true);
      expect(textIn(tester, 'Ciężar (kg)'), '');
      await swipe(tester, forward: false);
      expect(find.text('Squat'), findsOneWidget);
      expect(textIn(tester, 'Ciężar (kg)'), '22,5');
    });

    testWidgets('nie przerywa odliczania', (tester) async {
      await open(
        tester,
        _session([
          TimedExercise(name: 'Plank', duration: const Duration(minutes: 2)),
          _exercise('Squat'),
        ]),
      );
      await tester.tap(find.text('Odliczaj'));
      await tester.pump(const Duration(seconds: 11));
      await swipe(tester, forward: true);
      await swipe(tester, forward: false);
      expect(find.text('Pauza'), findsOneWidget);
      expect(find.text('Odliczaj'), findsNothing);
      await tester.tap(find.text('Pauza'));
      await tester.pump();
    });
  });

  testWidgets('przygotowanie pamięta się dla ćwiczenia, nie dla ekranu', (
    tester,
  ) async {
    final repository = FakeSettingsRepository();
    final plank = TimedExercise(
      name: 'Plank',
      duration: const Duration(seconds: 30),
    );
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      SettingsScope(
        controller: SettingsController(repository),
        child: MaterialApp(
          home: SessionScreen(
            session: _session([plank, plank]),
            history: history,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Oba ekrany są już zbudowane, zanim zmieni się ustawienie.
    await swipe(tester, forward: true);
    await tester.tap(find.byTooltip('Krótsze przygotowanie'));
    await tester.pumpAndSettle();
    expect(find.text('5 s'), findsOneWidget);
    expect(
      repository.value.preparationFor('Plank'),
      const Duration(seconds: 5),
    );

    await swipe(tester, forward: false);
    expect(find.text('5 s'), findsOneWidget);
  });

  group('zapis na wypadek zamknięcia aplikacji', () {
    testWidgets('trening bez serii nie rusza cudzego zapisu', (tester) async {
      const other = {'workout': 'wcześniejszy trening'};
      history.unfinishedJson = other;
      await open(tester, _session([_exercise('Squat'), _exercise('Row')]));
      await swipe(tester, forward: true);
      expect(history.unfinishedJson, same(other));
    });

    testWidgets('po cofnięciu jedynej serii usuwa własny zapis', (
      tester,
    ) async {
      await open(tester, _session([_exercise('Squat')]));
      await tester.enterText(field('Ciężar (kg)'), '60');
      await tester.tap(find.text('Zapisz serię'));
      await tester.pumpAndSettle();
      expect(history.unfinishedJson, isNotNull);
      await tester.ensureVisible(find.byTooltip('Cofnij serię'));
      await tester.tap(find.byTooltip('Cofnij serię'));
      await tester.pumpAndSettle();
      expect(history.unfinishedJson, isNull);
    });
  });

  testWidgets('poprawiona seria daje nową korektę', (tester) async {
    await open(tester, _session([_exercise('Squat', sets: 3)]));
    Future<void> save(String reserve) async {
      await tester.enterText(field('Ciężar (kg)'), '100');
      await tester.tap(find.byTooltip(reserve));
      await tester.pump();
      await tester.tap(find.text('Zapisz serię'));
      await tester.pumpAndSettle();
      if (find.byType(RestView).evaluate().isNotEmpty) {
        await tester.tap(find.text('Pomiń'));
        await tester.pumpAndSettle();
      }
    }

    await save('RIR 4');
    await tester.tap(find.byTooltip('Bez zmian'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Bez zmian'), findsNothing);

    await tester.ensureVisible(find.byTooltip('Cofnij serię'));
    await tester.tap(find.byTooltip('Cofnij serię'));
    await tester.pumpAndSettle();
    await save('RIR 0');
    expect(find.text('Seria 1: RIR 0 zamiast 2'), findsOneWidget);
  });

  testWidgets('cofnięty zegar telefonu nie blokuje zakończenia', (
    tester,
  ) async {
    final start = DateTime(2026, 12, 21, 12);
    final earlier = start.subtract(const Duration(minutes: 1));
    await withClock(Clock.fixed(earlier), () async {
      await open(
        tester,
        _session([_exercise('Squat', sets: 1)], startedAt: start)
          ..logSet(0, _set(6, 60)),
      );
      await tester.tap(find.text('Zakończ trening'));
      await tester.pumpAndSettle();
    });
    expect(find.text('Trening ukończony'), findsOneWidget);
    expect(history.saved.single.duration, Duration.zero);
  });

  group('rozgrzewka z masą ciała', () {
    final pullUp = _exercise(
      'Pull-up',
      usesBodyweight: true,
      rampUp: RampUp.parse('4 BW, 3 @ 80%'),
    );

    testWidgets('przyjmuje cel 0 kg, czyli samą masę ciała', (tester) async {
      await open(tester, _session([pullUp])..setBodyWeight(80));
      await tester.tap(find.byTooltip('Obciążenie: więcej'));
      await tester.pumpAndSettle();
      expect(textIn(tester, 'Obciążenie'), '0');
      expect(find.textContaining('podaj'), findsNothing);
      expect(find.text('3 powt. · masa ciała'), findsOneWidget);
    });

    testWidgets('podpowiedź 0 kg działa, zanim znana jest masa ciała', (
      tester,
    ) async {
      history.saved.add(
        CompletedWorkout(
          workoutName: 'W',
          startedAt: DateTime(2026, 12, 19, 12),
          finishedAt: DateTime(2026, 12, 19, 13),
          logs: [
            ExerciseLog(
              exerciseName: 'Pull-up',
              exercise: pullUp,
              results: [_set(6, 0), _set(6, 0)],
            ),
          ],
        ),
      );
      final session = _session([pullUp]);
      await open(tester, session);
      expect(tester.takeException(), isNull);
      expect(session.targetWeightFor(0), 0);
    });
  });
}
