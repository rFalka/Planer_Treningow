import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/plan_json.dart';
import 'package:planer_treningow/data/plan_repository.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/exercise_library.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/ramp_up_draft.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/side_sets.dart';
import 'package:planer_treningow/domain/weekday.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/editor/exercise_form_screen.dart';
import 'package:planer_treningow/ui/protocol/unit_menu.dart';
import 'package:planer_treningow/ui/widgets/large_title_bar.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/ui/formatting.dart';

import 'cells.dart';
import 'fakes.dart';

Exercise _exercise(String name) =>
    StrengthExercise(name: name, reps: IntRange.exactly(5));

TrainingPlan _plan(List<Workout> workouts) =>
    TrainingPlan(id: 'moj', name: 'Mój plan', workouts: workouts);

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

void main() {
  late FakePlanRepository plans;

  Future<void> openApp(
    WidgetTester tester, {
    List<TrainingPlan> own = const [],
    Size screen = const Size(412, 892),
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    plans = FakePlanRepository(own);
    await tester.pumpWidget(
      PlannerApp(
        plans: plans,
        samples: FakePlanRepository([shortPlan]),
        history: FakeHistoryRepository(),
        clients: FakeClientRepository(),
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

  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text));

  Future<void> tapTooltip(WidgetTester tester, String text) =>
      tap(tester, find.byTooltip(text));

  Future<void> enter(WidgetTester tester, String label, String text) async {
    await tester.ensureVisible(_field(label));
    await tester.enterText(_field(label), text);
    await tester.pumpAndSettle();
  }

  Future<TrainingPlan> savedPlan() async => (await plans.loadAll()).single;

  /// Otwiera pierwszy trening własnego planu na wybranej zakładce.
  Future<void> openWorkout(WidgetTester tester, String tab) async {
    await tapTooltip(tester, 'Edytuj: Mój plan');
    await tapText(tester, 'A');
    await tapText(tester, tab);
  }

  testWidgets('trening może mieć dzień tygodnia', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([
          Workout(
            name: 'A',
            description: 'Góra',
            mainExercises: [_exercise('OHP')],
          ),
        ]),
      ],
      screen: const Size(320, 640),
    );
    Future<Weekday?> day() async => (await savedPlan()).workouts.first.day;

    await tapTooltip(tester, 'Edytuj: Mój plan');
    await tapTooltip(tester, 'Dodaj trening');
    await enter(tester, 'Nazwa', 'B');
    await tapText(tester, 'Śr');
    await tapText(tester, 'Zapisz');
    await tap(tester, find.byType(CircleBackButton));
    expect((await savedPlan()).workouts.last.day, Weekday.wednesday);
    expect(find.text('Środa'), findsOneWidget);

    await tapText(tester, 'A');
    await tapTooltip(tester, 'Zmień nazwę');
    await tapText(tester, 'Pn');
    await tapText(tester, 'Pt');
    await tapText(tester, 'Zapisz');
    expect(await day(), Weekday.friday);
    // Zmiana ćwiczeń nie gubi dnia.
    await tapText(tester, 'Część główna (1)');
    await tapTooltip(tester, 'Więcej: OHP');
    await tapText(tester, 'Powiel');
    expect(await day(), Weekday.friday);

    // Drugie dotknięcie usuwa dzień.
    await tapTooltip(tester, 'Zmień nazwę');
    await tapText(tester, 'Pt');
    await tapText(tester, 'Zapisz');
    expect(await day(), isNull);

    await tapTooltip(tester, 'Zmień nazwę');
    await tapText(tester, 'Nd');
    await tapText(tester, 'Zapisz');
    await tap(tester, find.byType(CircleBackButton));
    await tap(tester, find.byType(CircleBackButton));
    expect(find.text('Niedziela · Góra'), findsOneWidget);
  });

  testWidgets('nowy plan: od nazwy do rozpoczęcia treningu', (tester) async {
    await openApp(tester);
    await tapTooltip(tester, 'Nowy plan');
    await tapText(tester, 'Zapisz');
    expect(find.text('Wpisz nazwę.'), findsOneWidget);
    await enter(tester, 'Nazwa', 'Pull-up');
    await tapText(tester, 'Zapisz');

    await tapTooltip(tester, 'Dodaj trening');
    await enter(tester, 'Nazwa', 'Monday');
    await tapText(tester, 'Zapisz');

    await tapTooltip(tester, 'Wklej listę z PDF');
    await tester.enterText(
      find.byType(TextField),
      'Main Workout Warm-up\nAirBike 60 seconds\nPushups 6',
    );
    await tester.pumpAndSettle();
    expect(find.text('Main Workout Warm-up'), findsOneWidget);
    await tapText(tester, 'Dodaj ćwiczenia (2)');

    await tapText(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await enter(tester, 'Nazwa ćwiczenia', 'Weighted Dips');
    await enter(tester, 'Powtórzenia', '8-10');
    await enter(tester, 'RIR', '2-2-1');
    await enter(tester, 'Przerwa', '4 minutes');
    await enter(tester, 'Tempo', '20x1');
    await tapText(tester, 'Wklej');
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Dips: 5 reps BW, 4 reps @ ~50% added target set weight',
    );
    await tapText(tester, 'Wczytaj');
    expect(tester.textIn('Seria rozgrzewkowa 2: ciężar'), '50');
    await enter(
      tester,
      'Opis i uwagi (opcjonalnie)',
      '- Form: full elbow\nlockout at the top',
    );
    await tapText(tester, 'Zapisz');
    expect(
      find.text(
        '${keepUnits('3 × 8–10 powt.')} · 20x1 · RIR\u00A02-2-1 · '
        'przerwa\u00A04\u00A0min',
      ),
      findsOneWidget,
    );

    final workout = (await savedPlan()).workouts.single;
    final dips = workout.exercisesIn(WorkoutPhase.main).single;
    expect(workout.exercisesIn(WorkoutPhase.warmUp), hasLength(2));
    expect(dips.rampUp.toString(), '5 BW, 4 @ 50%');
    expect(dips.notes, ['Form: full elbow lockout at the top']);

    await tap(tester, find.byType(CircleBackButton));
    await tap(tester, find.byType(CircleBackButton));
    await tapText(tester, 'Monday');
    await tapText(tester, 'Rozpocznij trening');
    expect(find.text('AirBike'), findsOneWidget);
  });

  testWidgets('wklejony tekst traci niewidoczne znaki, kursor zostaje', (
    tester,
  ) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    const pasted = 'Weighted\r\nPull-up';
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: pasted,
        selection: TextSelection.collapsed(offset: pasted.length),
      ),
    );
    await tester.pumpAndSettle();

    final name = tester.widget<TextField>(_field('Nazwa ćwiczenia'));
    expect(name.controller?.text, 'Weighted Pull-up');
    expect(name.controller?.selection.extentOffset, 'Weighted Pull-up'.length);
  });

  testWidgets('treningu bez ćwiczeń głównych nie da się rozpocząć', (
    tester,
  ) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await tapText(tester, 'A');
    final button = find.widgetWithText(
      FilledButton,
      'Najpierw dodaj ćwiczenia główne',
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
  });

  testWidgets('błędy są przy polach, a ćwiczenie się nie zapisuje', (
    tester,
  ) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await enter(tester, 'Powtórzenia', 'dużo');
    await enter(tester, 'RIR', '2-1');
    await enter(tester, 'Przerwa', '3');
    await enter(tester, 'Tempo', '20');
    await tapText(tester, 'Dodaj serię rozgrzewkową');
    await tapText(tester, 'Dodaj serię rozgrzewkową');
    await tester.enterCell('Seria rozgrzewkowa 2: ciężar', '120');
    await tapText(tester, 'Zapisz');

    expect(find.text('Wpisz nazwę ćwiczenia.'), findsOneWidget);
    expect(find.text('Nie rozumiem zakresu „dużo”.'), findsOneWidget);
    expect(
      find.text('Podaj 1 wartość albo 3, po jednej na serię.'),
      findsOneWidget,
    );
    expect(find.textContaining('Nie rozumiem czasu „3”'), findsOneWidget);
    expect(find.textContaining('Tempo „20”'), findsOneWidget);
    // Obie serie bez powtórzeń.
    expect(find.text('Od 1 do 99.'), findsNWidgets(2));
    expect(find.text('Od 1 do 100%.'), findsOneWidget);
    expect((await savedPlan()).workouts.single.steps, isEmpty);
  });

  testWidgets('poprawienie liczby serii usuwa błąd przy RIR', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await enter(tester, 'Serie', '23');
    await enter(tester, 'RIR', '1-0');
    await tap(tester, _field('Tempo'));
    const error = 'Podaj 1 wartość albo 23, po jednej na serię.';
    expect(find.text(error), findsOneWidget);

    await enter(tester, 'Serie', '2');
    expect(find.text(error), findsNothing);
    expect(find.textContaining('po jednej na serię'), findsNothing);
  });

  testWidgets('każda strona może mieć inną liczbę serii', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    Future<Exercise> saved() async => (await savedPlan()).workouts.single
        .exercisesIn(WorkoutPhase.main)
        .single;

    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await enter(tester, 'Nazwa ćwiczenia', 'Split Squat');
    await enter(tester, 'Powtórzenia', '6-8');
    expect(find.text('Różna liczba serii na stronę'), findsNothing);
    await tapText(tester, 'Osobno na każdą stronę');
    await tapText(tester, 'Różna liczba serii na stronę');
    expect(_field('Serie'), findsNothing);
    await enter(tester, 'Serie: lewa', '2');
    await enter(tester, 'RIR', '2-1');
    await tapText(tester, 'Zapisz');
    // RIR podaje się na serie strony, która ma ich więcej.
    expect(
      find.text('Podaj 1 wartość albo 3, po jednej na serię.'),
      findsOneWidget,
    );
    await enter(tester, 'RIR', '2-1-1');
    await tapText(tester, 'Zapisz');
    expect((await saved()).sideSets, SideSets(left: 2, right: 3));
    expect(
      find.textContaining(keepUnits('P: 3, L: 2 × 6–8 powt.')),
      findsOneWidget,
    );

    // Powrót do jednego pola zostawia większą liczbę.
    await tapText(tester, 'Split Squat');
    expect(
      tester.widget<TextField>(_field('Serie: lewa')).controller!.text,
      '2',
    );
    await tapText(tester, 'Różna liczba serii na stronę');
    expect(tester.widget<TextField>(_field('Serie')).controller!.text, '3');
    await tapText(tester, 'Zapisz');
    expect((await saved()).sideSets, isNull);
    expect((await saved()).sets, 3);
  });

  testWidgets('w superserii liczy się strona z większą liczbą serii', (
    tester,
  ) async {
    await openApp(
      tester,
      own: [
        _plan([
          Workout(
            name: 'A',
            mainExercises: [
              StrengthExercise(
                name: 'Row',
                reps: IntRange(8, 10),
                sets: 4,
                group: 'S',
              ),
              StrengthExercise(
                name: 'Split Squat',
                reps: IntRange(6, 8),
                sets: 4,
                perSide: true,
                group: 'S',
              ),
            ],
          ),
        ]),
      ],
    );
    await openWorkout(tester, 'Część główna (2)');
    await tapText(tester, 'Split Squat');
    await tapText(tester, 'Różna liczba serii na stronę');
    await enter(tester, 'Serie: prawa', '2');
    await tapText(tester, 'Zapisz');
    // Lewa ma dalej 4 serie, tyle co Row.
    expect(find.textContaining('L: 4, P: 2'), findsOneWidget);

    await tapText(tester, 'Split Squat');
    await enter(tester, 'Serie: lewa', '1');
    await tapText(tester, 'Zapisz');
    expect(find.textContaining('najwyżej o 1'), findsOneWidget);
  });

  testWidgets('opis przerw z planu rozdziela się na dwa pola', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await enter(tester, 'Nazwa ćwiczenia', 'Cable Lateral Raise');
    await enter(tester, 'Powtórzenia', '12-15');
    await enter(
      tester,
      'Przerwa',
      '1 minute between arms, 2 minutes between exercises',
    );
    // Ćwiczenie jednostronne pozwala wskazać stronę początkową.
    await tapText(tester, 'Lewej');
    await tapText(tester, 'Zapisz');

    final saved = (await savedPlan()).workouts.single.steps.single.exercise;
    expect(saved.perSide, isTrue);
    expect(saved.sideRest, const Duration(minutes: 1));
    expect(saved.rest, const Duration(minutes: 2));
    expect(saved.startSide, Side.left);
    expect(find.textContaining('od\u00A0lewej\u00A0strony'), findsOneWidget);

    // Po wyłączeniu stron strona początkowa znika.
    await tapText(tester, 'Cable Lateral Raise');
    await tapText(tester, 'Osobno na każdą stronę');
    await tapText(tester, 'Zapisz');
    final changed = (await savedPlan()).workouts.single.steps.single.exercise;
    expect(changed.startSide, isNull);
    expect(changed.perSide, isFalse);
  });

  testWidgets('skok ciężaru ustawia się przy ćwiczeniu z ciężarem', (
    tester,
  ) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await enter(tester, 'Nazwa ćwiczenia', 'Weighted Pull-up');
    await enter(tester, 'Powtórzenia', '3-5');
    expect(
      tester.widget<TextField>(_field('Skok ciężaru (kg)')).controller!.text,
      '2,5',
    );
    await enter(tester, 'Skok ciężaru (kg)', '0');
    await tapText(tester, 'Zapisz');
    expect(find.text('Skok ciężaru: wpisz od 0 do 50 kg.'), findsOneWidget);

    await enter(tester, 'Skok ciężaru (kg)', '1,25');
    await tapText(tester, 'Zapisz');
    final saved = (await savedPlan()).workouts.single.steps.single.exercise;
    expect(saved.weightStepKg, 1.25);
    expect(find.textContaining('skok\u00A01,25\u00A0kg'), findsOneWidget);

    // Bez ciężaru nie ma czego podbijać, więc pole znika.
    await tapText(tester, 'Weighted Pull-up');
    await tapText(tester, 'Zapisuj ciężar');
    expect(_field('Skok ciężaru (kg)'), findsNothing);
  });

  testWidgets('ćwiczenie można oznaczyć jako z masą ciała', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await enter(tester, 'Nazwa ćwiczenia', 'Dip');
    await enter(tester, 'Powtórzenia', '5-8');
    await tapText(tester, 'Z masą ciała');
    await tapText(tester, 'Zapisz');

    final saved = (await savedPlan()).workouts.single.steps.single.exercise;
    expect(saved.usesBodyweight, isTrue);
    expect(find.textContaining('z\u00A0masą\u00A0ciała'), findsOneWidget);
  });

  testWidgets('tryb asystenta wybiera się przy ćwiczeniu z ciężarem', (
    tester,
  ) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await enter(tester, 'Nazwa ćwiczenia', 'Back Squat');
    await enter(tester, 'Powtórzenia', '8-10');
    expect(find.text('Asystent progresji'), findsOneWidget);

    await tapText(tester, 'Do RIR');
    await tapText(tester, 'Zapisz');

    final saved = (await savedPlan()).workouts.single.steps.single.exercise;
    expect(
      (saved as StrengthExercise).progression,
      ProgressionMode.loadToReserve,
    );
  });

  testWidgets('AMRAP wpisuje się jako „A” w RIR, a izolację przełącznikiem', (
    tester,
  ) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await enter(tester, 'Nazwa ćwiczenia', 'Lateral Raise');
    await enter(tester, 'Powtórzenia', '12-15');
    await enter(tester, 'Serie', '3');
    await enter(tester, 'RIR', '2-2-A');
    await tapText(tester, 'Izolowane');
    await tapText(tester, 'Zapisz');

    final saved = (await savedPlan()).workouts.single.steps.single.exercise;
    expect(saved.reserveText, '2-2-A');
    expect(saved.isAmrapSet(2), isTrue);
    expect(saved.isIsolation, isTrue);
    expect(find.textContaining('RIR\u00A02-2-A'), findsOneWidget);
  });

  testWidgets('datę testu dodaje się pod treningami planu', (tester) async {
    final squat = StrengthExercise(
      name: 'Back Squat',
      reps: IntRange(5, 5),
      sets: 4,
      tracksWeight: true,
    );
    final pullUp = StrengthExercise(
      name: 'Pull-up',
      reps: IntRange(5, 8),
      sets: 3,
      tracksWeight: true,
      usesBodyweight: true,
    );
    await openApp(
      tester,
      own: [
        _plan([
          Workout(name: 'A', mainExercises: [squat, pullUp]),
        ]),
      ],
    );
    await tapTooltip(tester, 'Edytuj: Mój plan');
    await tapText(tester, 'Dodaj datę testu');

    // Bez ćwiczenia test się nie zapisze.
    await tapText(tester, 'Zapisz');
    expect(
      find.text('Test: wybierz co najmniej jedno ćwiczenie.'),
      findsOneWidget,
    );

    await tapText(tester, 'Back Squat');
    await tapText(tester, 'xRM');
    await tester.enterText(_field('Powtórzenia (2–12)'), '3');
    await tapText(tester, 'Pull-up');
    await tap(tester, find.text('Maks.').last);
    await tapText(tester, '14 dni');
    await tapText(tester, 'Zapisz');

    final test = (await savedPlan()).tests.single;
    expect(test.taper, TaperMode.days14);
    expect(test.exercises.map((exercise) => exercise.label), [
      '3RM',
      'maks. powtórzeń',
    ]);
    expect(
      find.textContaining('Back Squat 3RM, Pull-up maks.'),
      findsOneWidget,
    );

    await tapTooltip(tester, 'Usuń test ${formatShortDate(test.date)}');
    expect((await savedPlan()).tests, isEmpty);
  });

  testWidgets('zmiana nazwy ćwiczenia przechodzi do daty testu', (
    tester,
  ) async {
    final plan =
        _plan([
          Workout(name: 'A', mainExercises: [_exercise('OHP')]),
        ]).copyWith(
          fixedTests: [
            TestDay(
              date: DateTime(2030, 2),
              exercises: [
                TestedExercise(name: 'OHP', kind: TestKind.oneRepMax),
              ],
            ),
          ],
        );
    await openApp(tester, own: [plan]);
    await openWorkout(tester, 'Część główna (1)');
    await tapText(tester, 'OHP');
    await enter(tester, 'Nazwa ćwiczenia', 'Overhead Press');
    await tapText(tester, 'Zapisz');

    final test = (await savedPlan()).tests.single;
    expect(test.exercises.single.name, 'Overhead Press');
    await tapTooltip(tester, 'Wstecz');
    expect(find.text('Overhead Press 1RM'), findsOneWidget);

    // Usunięte ćwiczenie zostaje w teście z dopiskiem, bo usunięcie można
    // cofnąć.
    await tapText(tester, 'A');
    await tapText(tester, 'Część główna (1)');
    await tapText(tester, 'Usuń wszystkie');
    await tapTooltip(tester, 'Wstecz');
    expect(find.text('Overhead Press (nie ma go w planie)'), findsOneWidget);
  });

  testWidgets('asystenta można wyłączyć dla całego planu', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await tapTooltip(tester, 'Edytuj: Mój plan');

    await tapText(tester, 'Podpowiedzi asystenta');

    expect((await savedPlan()).assistantEnabled, isFalse);
  });

  testWidgets('w superserii więcej serii idzie pierwsze, różnica do 1', (
    tester,
  ) async {
    StrengthExercise exercise(String name, int sets) => StrengthExercise(
      name: name,
      reps: IntRange(12, 15),
      sets: sets,
      group: 'Shoulder Superset',
    );
    await openApp(
      tester,
      own: [
        _plan([
          Workout(
            name: 'A',
            mainExercises: [exercise('Lateral', 2), exercise('Reverse Fly', 2)],
          ),
        ]),
      ],
    );
    await openWorkout(tester, 'Część główna (2)');

    await tapText(tester, 'Reverse Fly');
    await enter(tester, 'Serie', '3');
    await tapText(tester, 'Zapisz');
    expect(
      find.text(
        '„Reverse Fly” ma więcej serii, więc w superserii idzie '
        'pierwsze.',
      ),
      findsOneWidget,
    );
    final saved = (await savedPlan()).workouts.single.exercisesIn(
      WorkoutPhase.main,
    );
    expect(saved.map((exercise) => exercise.name), ['Reverse Fly', 'Lateral']);

    await tapText(tester, 'Lateral');
    await enter(tester, 'Serie', '5');
    await tapText(tester, 'Zapisz');
    expect(
      find.text(
        'W superserii liczba serii może się różnić najwyżej o 1, '
        'a „Reverse Fly” ma 3.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('kliknięcie w liczbę serii zaznacza ją całą', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await tap(tester, _field('Serie'));
    final controller = tester.widget<TextField>(_field('Serie')).controller!;
    expect(controller.text, '3');
    expect(controller.selection.textInside(controller.text), '3');
  });

  testWidgets('wybranie podpowiedzi wypełnia formularz', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await enter(tester, 'Nazwa ćwiczenia', 'squ');
    await tapText(tester, 'Squat');
    await tapText(tester, 'Zapisz i dodaj następne');

    // Formularz następnego ćwiczenia jest pusty.
    expect(find.text('Nowe ćwiczenie'), findsOneWidget);
    expect(find.text('Squat'), findsNothing);
    final saved = (await savedPlan()).workouts.single.steps.single.exercise;
    expect(saved.target, '6–8 powt.');
    expect(saved.rampUp.toString(), '8 bar, 6 @ 70%');
    expect(saved.notes, ['Whole foot on the floor']);
  });

  group('serie rozgrzewkowe', () {
    Future<Exercise> saved() async => (await savedPlan()).workouts.single
        .exercisesIn(WorkoutPhase.main)
        .single;

    Future<void> openForm(WidgetTester tester, [Exercise? exercise]) async {
      await openApp(
        tester,
        own: [
          _plan([
            Workout(name: 'A', mainExercises: [?exercise]),
          ]),
        ],
      );
      await openWorkout(tester, 'Część główna (${exercise == null ? 0 : 1})');
      if (exercise == null) {
        await tapTooltip(tester, 'Dodaj ćwiczenie');
        await enter(tester, 'Nazwa ćwiczenia', 'Squat');
        await enter(tester, 'Powtórzenia', '5');
      } else {
        await tapText(tester, exercise.name);
      }
    }

    /// Zmienia jednostkę ciężaru w serii o numerze [set].
    Future<void> chooseUnit(WidgetTester tester, int set, String name) async {
      await tap(
        tester,
        find.byWidgetPredicate((widget) => widget is UnitMenu).at(set - 1),
      );
      await tapText(tester, name);
    }

    testWidgets('każda ma własny wiersz z powtórzeniami i ciężarem', (
      tester,
    ) async {
      await openForm(tester);
      await tapText(tester, 'Dodaj serię rozgrzewkową');
      // Pisze się od razu w nowym wierszu, a pierwsza seria jest ze sztangą.
      tester.testTextInput.enterText('10');
      await tester.pumpAndSettle();
      expect(find.text('bar'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(_field('Ciężar sztangi (kg)'))
            .controller
            ?.text,
        '20',
      );
      await tapText(tester, 'Dodaj serię rozgrzewkową');
      tester.testTextInput.enterText('6');
      // Klawiatura przechodzi od powtórzeń do ciężaru.
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('60');
      await tester.pumpAndSettle();
      await tapText(tester, 'Dodaj serię rozgrzewkową');
      await tester.enterCell('Seria rozgrzewkowa 3: powtórzenia', '3');
      await chooseUnit(tester, 3, 'stały ciężar w kg');
      await tester.enterCell('Seria rozgrzewkowa 3: ciężar', '82,5');
      await tapText(tester, 'Zapisz');
      expect((await saved()).rampUp.toString(), '10 bar, 6 @ 60%, 3 @ 82.5 kg');
      expect((await saved()).rampUp?.barKg, 20);
    });

    testWidgets('zapisane wracają do wierszy, a przytrzymanie je przestawia', (
      tester,
    ) async {
      await openForm(
        tester,
        StrengthExercise(
          name: 'Dips',
          reps: IntRange.exactly(5),
          tracksWeight: true,
          rampUp: RampUp.parse('5 BW, 4 @ 50%, 2 @ 80%'),
        ),
      );
      expect(find.text('BW'), findsOneWidget);
      expect(tester.textIn('Seria rozgrzewkowa 3: ciężar'), '80');
      final last = cell('Seria rozgrzewkowa 3: powtórzenia');
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(last));
      await tester.pump(const Duration(milliseconds: 600));
      for (var step = 0; step < 8; step++) {
        await gesture.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      // Przestawianie nie otwiera komórki do pisania.
      expect(tester.testTextInput.isVisible, isFalse);
      await tap(tester, find.byTooltip('Usuń: Seria rozgrzewkowa 1'));
      await tapText(tester, 'Zapisz');
      expect((await saved()).rampUp.toString(), '2 @ 80%, 4 @ 50%');
    });

    testWidgets('bez wierszy ćwiczenie nie ma serii rozgrzewkowych', (
      tester,
    ) async {
      await openForm(
        tester,
        StrengthExercise(
          name: 'Squat',
          reps: IntRange.exactly(5),
          tracksWeight: true,
          rampUp: RampUp.parse('8 @ 50%'),
        ),
      );
      await tap(tester, find.byTooltip('Usuń: Seria rozgrzewkowa 1'));
      expect(_field('Ciężar sztangi (kg)'), findsNothing);
      await tapText(tester, 'Zapisz');
      expect((await saved()).rampUp, isNull);
    });

    testWidgets('przy masie ciała pierwsza jest bez obciążenia', (
      tester,
    ) async {
      await openForm(
        tester,
        StrengthExercise(
          name: 'Pull-up',
          reps: IntRange.exactly(5),
          tracksWeight: true,
          usesBodyweight: true,
        ),
      );
      await tapText(tester, 'Dodaj serię rozgrzewkową');
      expect(find.text('BW'), findsOneWidget);
    });
  });

  testWidgets('seria z samą sztangą podpowiada sztangę 20 kg', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    expect(_field('Ciężar sztangi (kg)'), findsNothing);
    await tapText(tester, 'Dodaj serię rozgrzewkową');
    await tester.enterCell('Seria rozgrzewkowa 1: powtórzenia', '10');
    final bar = tester.widget<TextField>(_field('Ciężar sztangi (kg)'));
    expect(bar.controller?.text, '20');

    // Wpisany ciężar sztangi zostaje, gdy seria zmieni się tam i z powrotem.
    await enter(tester, 'Ciężar sztangi (kg)', '15');
    for (final unit in ['masa ciała (BW)', 'sama sztanga (bar)']) {
      await tap(tester, find.byType(UnitMenu<RampUnit>));
      await tapText(tester, unit);
    }
    expect(bar.controller?.text, '15');

    await enter(tester, 'Ciężar sztangi (kg)', '');
    await tapText(tester, 'Zapisz');
    expect(
      find.text('Seria z samą sztangą wymaga podania ciężaru sztangi.'),
      findsOneWidget,
    );
  });

  testWidgets('niezapisane ćwiczenie nie ginie bez pytania', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Część główna (0)');
    await tapTooltip(tester, 'Dodaj ćwiczenie');
    await enter(tester, 'Nazwa ćwiczenia', 'Dips');

    await tapTooltip(tester, 'Zamknij bez zapisu');
    await tapText(tester, 'Wróć do edycji');
    expect(find.text('Dips'), findsOneWidget);

    await tapTooltip(tester, 'Zamknij bez zapisu');
    await tapText(tester, 'Odrzuć');
    expect(find.text('Część główna (0)'), findsOneWidget);
  });

  group('lista ćwiczeń', () {
    final workout = Workout(
      name: 'A',
      mainExercises: [_exercise('Squat'), _exercise('RDL'), _exercise('Dips')],
    );

    Future<List<String>> savedNames() async => [
      for (final step in (await savedPlan()).workouts.first.steps)
        step.exercise.name,
    ];

    testWidgets('przeciągnięcie zmienia kolejność', (tester) async {
      await openApp(
        tester,
        own: [
          _plan([workout]),
        ],
      );
      await openWorkout(tester, 'Część główna (3)');
      final handle = find.byIcon(Icons.drag_handle_rounded).first;
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(const Duration(milliseconds: 200));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(await savedNames(), ['RDL', 'Dips', 'Squat']);
    });

    testWidgets('powielenie wstawia kopię obok', (tester) async {
      await openApp(
        tester,
        own: [
          _plan([workout]),
        ],
      );
      await openWorkout(tester, 'Część główna (3)');
      await tapTooltip(tester, 'Więcej: Squat');
      await tapText(tester, 'Powiel');
      expect(await savedNames(), ['Squat', 'Squat', 'RDL', 'Dips']);
    });

    testWidgets('usunięcie można cofnąć', (tester) async {
      await openApp(
        tester,
        own: [
          _plan([workout]),
        ],
      );
      await openWorkout(tester, 'Część główna (3)');
      await tapTooltip(tester, 'Więcej: RDL');
      await tapText(tester, 'Usuń');
      expect(await savedNames(), ['Squat', 'Dips']);
      await tapText(tester, 'Cofnij');
      expect(await savedNames(), ['Squat', 'RDL', 'Dips']);
    });

    testWidgets('kolejna zmiana wycofuje możliwość cofnięcia', (tester) async {
      await openApp(
        tester,
        own: [
          _plan([workout]),
        ],
      );
      await openWorkout(tester, 'Część główna (3)');
      await tapTooltip(tester, 'Więcej: RDL');
      await tapText(tester, 'Usuń');
      await tapTooltip(tester, 'Więcej: Squat');
      await tapText(tester, 'Powiel');
      expect(find.text('Cofnij'), findsNothing);
      expect(await savedNames(), ['Squat', 'Squat', 'Dips']);
    });
  });

  testWidgets('blok na wklejonej liście kończy się jednym kliknięciem', (
    tester,
  ) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Rozgrzewka (0)');
    await tapTooltip(tester, 'Wklej listę z PDF');
    await tester.enterText(
      find.byType(TextField),
      'Banded Rotation\nExternal\n10\nCuban\n10\nPushups\n6',
    );
    await tester.pumpAndSettle();
    expect(find.text('Blok: Banded Rotation'), findsNWidgets(3));

    await tapTooltip(tester, 'Zakończ blok przed: Pushups');
    expect(find.text('Blok: Banded Rotation'), findsNWidgets(2));
    await tapText(tester, 'Dodaj ćwiczenia (3)');
    final saved = (await savedPlan()).workouts.single.steps;
    expect(saved.map((step) => step.exercise.group), [
      'Banded Rotation',
      'Banded Rotation',
      null,
    ]);
  });

  group('superseria', () {
    Future<List<(String, String?)>> saved() async => [
      for (final step in (await savedPlan()).workouts.single.steps)
        (step.exercise.name, step.exercise.group),
    ];

    final separate = Workout(
      name: 'A',
      mainExercises: [_exercise('Squat'), _exercise('Raise'), _exercise('Fly')],
    );
    final joined = Workout(
      name: 'A',
      mainExercises: [
        _exercise('Squat'),
        _exercise('Raise').withGroup('Shoulder'),
        _exercise('Fly').withGroup('Shoulder'),
      ],
    );

    testWidgets('przycisk prowadzi przez nazwę i dwa ćwiczenia', (
      tester,
    ) async {
      await openApp(
        tester,
        own: [
          _plan([Workout(name: 'A')]),
        ],
      );
      await openWorkout(tester, 'Część główna (0)');
      await tapTooltip(tester, 'Dodaj superserię');
      await enter(tester, 'Nazwa', 'Shoulder Superset');
      await tapText(tester, 'Zapisz');

      expect(find.text('Ćwiczenie 1 · Shoulder Superset'), findsOneWidget);
      await enter(tester, 'Nazwa ćwiczenia', 'Cable Lateral Raise');
      await enter(tester, 'Powtórzenia', '12-15');
      await enter(tester, 'Serie', '2');
      await enter(tester, 'Przerwa', '2 min');
      await tapText(tester, 'Zapisz i dodaj drugie ćwiczenie');

      expect(find.text('Ćwiczenie 2 · Shoulder Superset'), findsOneWidget);
      for (final (label, text) in [('Serie', '2'), ('Przerwa', '2 min')]) {
        final field = tester.widget<TextField>(_field(label));
        expect(field.controller?.text, text);
      }
      await enter(tester, 'Nazwa ćwiczenia', 'Cable Reverse Fly');
      await enter(tester, 'Powtórzenia', '12-15');
      await tapText(tester, 'Zapisz i zakończ');

      expect(find.text('Shoulder Superset'), findsOneWidget);
      expect(await saved(), [
        ('Cable Lateral Raise', 'Shoulder Superset'),
        ('Cable Reverse Fly', 'Shoulder Superset'),
      ]);
    });

    testWidgets('gotowe ćwiczenia można połączyć i rozłączyć', (tester) async {
      await openApp(
        tester,
        own: [
          _plan([separate]),
        ],
      );
      await openWorkout(tester, 'Część główna (3)');
      await tapTooltip(tester, 'Więcej: Raise');
      await tapText(tester, 'Połącz z następnym w superserię');
      await enter(tester, 'Nazwa', 'Shoulder');
      await tapText(tester, 'Zapisz');
      expect(await saved(), [
        ('Squat', null),
        ('Raise', 'Shoulder'),
        ('Fly', 'Shoulder'),
      ]);

      await tapTooltip(tester, 'Blok: Shoulder');
      await tapText(tester, 'Rozłącz superserię');
      expect((await saved()).map((entry) => entry.$2), [null, null, null]);
    });

    testWidgets('całą superserię można usunąć', (tester) async {
      await openApp(
        tester,
        own: [
          _plan([joined]),
        ],
      );
      await openWorkout(tester, 'Część główna (3)');
      await tapTooltip(tester, 'Blok: Shoulder');
      await tapText(tester, 'Usuń superserię');
      expect(await saved(), [('Squat', null)]);
    });

    testWidgets('całą superserię można przesunąć', (tester) async {
      await openApp(
        tester,
        own: [
          _plan([joined]),
        ],
      );
      await openWorkout(tester, 'Część główna (3)');
      await tapTooltip(tester, 'Blok: Shoulder');
      expect(find.text('Przesuń niżej'), findsNothing);
      await tapText(tester, 'Przesuń wyżej');
      expect((await saved()).map((entry) => entry.$1), [
        'Raise',
        'Fly',
        'Squat',
      ]);

      await tapTooltip(tester, 'Blok: Shoulder');
      await tapText(tester, 'Przesuń niżej');
      expect((await saved()).map((entry) => entry.$1), [
        'Squat',
        'Raise',
        'Fly',
      ]);
    });

    testWidgets('ostatnie ćwiczenie nie ma się z czym połączyć', (
      tester,
    ) async {
      await openApp(
        tester,
        own: [
          _plan([separate]),
        ],
      );
      await openWorkout(tester, 'Część główna (3)');
      await tapTooltip(tester, 'Więcej: Fly');
      expect(find.text('Połącz z następnym w superserię'), findsNothing);
    });

    testWidgets('ćwiczenie można dopisać i wyjąć', (tester) async {
      await openApp(
        tester,
        own: [
          _plan([joined]),
        ],
      );
      await openWorkout(tester, 'Część główna (3)');
      await tapTooltip(tester, 'Blok: Shoulder');
      await tapText(tester, 'Dodaj do superserii');
      expect(find.text('Ćwiczenie 3 · Shoulder'), findsOneWidget);
      await enter(tester, 'Nazwa ćwiczenia', 'Shrug');
      await enter(tester, 'Powtórzenia', '10');
      await tapText(tester, 'Zapisz i zakończ');
      expect((await saved()).last, ('Shrug', 'Shoulder'));

      await tapTooltip(tester, 'Więcej: Raise');
      await tapText(tester, 'Wyjmij z superserii');
      expect(await saved(), [
        ('Squat', null),
        ('Fly', 'Shoulder'),
        ('Shrug', 'Shoulder'),
        ('Raise', null),
      ]);
    });

    testWidgets('podpowiedź nie przenosi starej superserii', (tester) async {
      final other = TrainingPlan(id: 'x', name: 'Inny', workouts: [joined]);
      await openApp(
        tester,
        own: [
          _plan([Workout(name: 'B')]),
          other,
        ],
      );
      await tapTooltip(tester, 'Edytuj: Mój plan');
      await tapText(tester, 'B');
      await tapText(tester, 'Część główna (0)');
      await tap(tester, find.byTooltip('Dodaj ćwiczenie').last);
      await enter(tester, 'Nazwa ćwiczenia', 'rai');
      await tapText(tester, 'Raise');
      await tapText(tester, 'Zapisz');
      final plan = (await plans.loadAll()).firstWhere((p) => p.id == 'moj');
      expect(plan.workouts.single.steps.single.exercise.group, isNull);
    });
  });

  testWidgets('rozgrzewkę można skopiować z innego treningu', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await openWorkout(tester, 'Rozgrzewka (0)');
    await tapText(tester, 'Skopiuj z innego treningu');
    await tapText(tester, 'Krótki trening (1)\nPlan testowy');
    expect(find.text('Arm Circles'), findsOneWidget);
    expect((await savedPlan()).workouts.single.steps, hasLength(1));

    // Pomyłkowe skopiowanie cofa się jednym kliknięciem.
    expect(find.text('Dodano ćwiczenia: 1'), findsOneWidget);
    await tapText(tester, 'Cofnij');
    expect((await savedPlan()).workouts.single.steps, isEmpty);
  });

  testWidgets('można usunąć całą rozgrzewkę i to cofnąć', (tester) async {
    final workout = Workout(
      name: 'A',
      warmUp: [_exercise('Arm Circles'), _exercise('Pushups')],
      mainExercises: [_exercise('Squat')],
    );
    Future<List<String>> saved() async => [
      for (final step in (await savedPlan()).workouts.single.steps)
        step.exercise.name,
    ];
    await openApp(
      tester,
      own: [
        _plan([workout]),
      ],
    );
    await openWorkout(tester, 'Rozgrzewka (2)');
    await tapText(tester, 'Usuń wszystkie');
    expect(await saved(), ['Squat']);
    expect(find.text('Usuń wszystkie'), findsNothing);

    await tapText(tester, 'Cofnij');
    expect(await saved(), ['Arm Circles', 'Pushups', 'Squat']);
  });

  testWidgets('przykładowy plan zmienia się dopiero po skopiowaniu', (
    tester,
  ) async {
    await openApp(tester);
    expect(find.byTooltip('Edytuj: Plan testowy'), findsNothing);
    await tapText(tester, 'Plan testowy');
    await tapText(tester, 'Skopiuj do moich planów');
    final copy = await savedPlan();
    expect(copy.id, isNot(shortPlan.id));
    expect(copy.workouts, hasLength(1));

    await tapTooltip(tester, 'Edytuj: Plan testowy');
    await tapTooltip(tester, 'Zmień nazwę');
    await enter(tester, 'Nazwa', 'Dla klienta');
    await tapText(tester, 'Zapisz');
    await tap(tester, find.byType(CircleBackButton));
    expect(find.text('Dla klienta'), findsOneWidget);
    expect(find.text('Plan testowy'), findsOneWidget);
  });

  testWidgets('usunięcie planu wymaga potwierdzenia', (tester) async {
    await openApp(tester, own: [_plan(const [])]);
    await tapTooltip(tester, 'Więcej: Mój plan');
    await tapText(tester, 'Usuń');
    await tapText(tester, 'Anuluj');
    expect(await plans.loadAll(), hasLength(1));

    await tapTooltip(tester, 'Więcej: Mój plan');
    await tapText(tester, 'Usuń');
    await tapText(tester, 'Usuń');
    expect(await plans.loadAll(), isEmpty);
  });

  testWidgets('nieudany zapis można ponowić', (tester) async {
    await openApp(
      tester,
      own: [
        _plan([Workout(name: 'A')]),
      ],
    );
    await tapTooltip(tester, 'Edytuj: Mój plan');
    plans.failuresLeft = 1;
    await tapTooltip(tester, 'Więcej: A');
    await tapText(tester, 'Powiel');
    expect(find.text('Brak miejsca na dysku.'), findsOneWidget);
    expect((await savedPlan()).workouts, hasLength(1));

    await tapText(tester, 'Ponów');
    expect((await savedPlan()).workouts.map((workout) => workout.name), [
      'A',
      'A (kopia)',
    ]);
  });

  testWidgets('zapis bez zmian zostawia każde ćwiczenie takim samym', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final samples = await tester.runAsync(
      AssetPlanRepository(rootBundle).loadAll,
    );
    Object json(Exercise exercise, WorkoutPhase phase) => planToJson(
      _plan([
        Workout(name: 'A').withExercises(phase, [exercise]),
      ]),
    );

    var checked = 0;
    for (final plan in samples!) {
      for (final step in plan.workouts.expand((workout) => workout.steps)) {
        ExerciseFormResult? result;
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push(
                    MaterialPageRoute<ExerciseFormResult>(
                      builder: (_) => ExerciseFormScreen(
                        phase: step.phase,
                        library: ExerciseLibrary(const [], step.phase),
                        initial: step.exercise,
                      ),
                    ),
                  );
                },
                child: const Text('Otwórz'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Otwórz'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Zapisz'));
        await tester.pumpAndSettle();
        expect(
          json(result!.exercise, step.phase),
          json(step.exercise, step.phase),
        );
        checked++;
      }
    }
    expect(checked, greaterThan(50));
  });
}
