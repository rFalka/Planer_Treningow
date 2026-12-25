import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/set_pattern/set_pattern.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/week_change.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/session_screen.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';
import 'package:planer_treningow/ui/widgets/pyramid_card.dart';
import 'package:planer_treningow/ui/widgets/pyramid_shape.dart';
import 'package:planer_treningow/ui/widgets/rep_total_bar.dart';
import 'package:planer_treningow/ui/widgets/rest_view.dart';

import 'cells.dart';
import 'fakes.dart';

const _phone = Size(412, 892);

PatternSet _row(int min, double share, {int? max, int? rir}) =>
    PatternSet(reps: IntRange(min, max ?? min), share: share, reserve: rir);

/// 5 × 75%, top set 3–5 powt., 6–8 × 90%, 10–12 × 80%.
StrengthExercise _pyramid({
  List<PatternSet>? before,
  List<PatternSet>? after,
  int? topReserve = 1,
  bool perSide = false,
  bool usesBodyweight = false,
  Duration rest = Duration.zero,
  List<WeekChange> changes = const [],
}) => StrengthExercise(
  name: 'Przysiad',
  reps: IntRange(3, 5),
  rest: rest,
  perSide: perSide,
  tracksWeight: true,
  usesBodyweight: usesBodyweight,
  pattern: Pyramid(
    before: before ?? [_row(5, 0.75)],
    topReserve: topReserve,
    after:
        after ?? [_row(6, 0.9, max: 8, rir: 2), _row(10, 0.8, max: 12, rir: 2)],
  ),
  changes: changes,
);

RepTotalExercise _total({
  int total = 30,
  int sets = 4,
  bool perSide = false,
  Duration rest = Duration.zero,
}) => RepTotalExercise(
  name: 'Wiosłowanie',
  total: total,
  sets: sets,
  rest: rest,
  perSide: perSide,
  tracksWeight: true,
);

SetResult _set(int reps, double kg, {int? rir}) =>
    SetResult(measure: Measure.reps, value: reps, weightKg: kg, reserve: rir);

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

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

/// Pole liczbowe w trakcie treningu z podpisem [label].
Finder _number(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is NumberField && widget.label == label,
  ),
  matching: find.byType(TextField),
);

Future<void> _usePhone(WidgetTester tester, [Size size = _phone]) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('kreator', () {
    late FakePlanRepository plans;

    Future<void> open(
      WidgetTester tester, {
      List<Exercise> exercises = const [],
      int weeks = 0,
      Size size = _phone,
    }) async {
      await _usePhone(tester, size);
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
      await _tap(tester, find.byTooltip('Edytuj: Mój plan'));
      if (weeks > 0) await _tap(tester, find.textContaining('Blok 1'));
      await _tap(tester, find.text('A'));
      await _tap(tester, find.text('Część główna (${exercises.length})'));
    }

    Future<Exercise> saved() async => (await plans.loadAll())
        .single
        .workouts
        .single
        .exercisesIn(WorkoutPhase.main)
        .single;

    Future<void> addSpecial(WidgetTester tester, String kind) async {
      await _tap(tester, find.text('Specjalistyczne'));
      await _tap(tester, find.text(kind));
      await tester.enterText(_field('Nazwa ćwiczenia'), 'Przysiad');
      await tester.pumpAndSettle();
    }

    /// Wybiera RIR w wierszu [label].
    Future<void> chooseReserve(
      WidgetTester tester,
      String label,
      String from,
      String choice,
    ) async {
      await _tap(tester, find.byTooltip('$label: $from'));
      await _tap(tester, find.text(choice).last);
    }

    testWidgets('piramida ma od razu gotowe wiersze, które można zmienić', (
      tester,
    ) async {
      await open(tester);
      await addSpecial(tester, 'Piramida');
      // Rozgrzewka jest częścią piramidy, a ciężar zapisuje się zawsze.
      expect(find.text('Serie rozgrzewkowe'), findsNothing);
      expect(find.text('Zapisuj ciężar'), findsNothing);
      expect(_field('RIR'), findsNothing);
      expect(_field('Tempo'), findsOneWidget);
      // Procent top setu to zawsze 100, więc nie ma czego wpisywać.
      expect(cell('Top set: % top setu'), findsNothing);
      expect(find.text('100%'), findsOneWidget);

      await tester.enterCell('Top set: powtórzenia', '2,4');
      expect(tester.textIn('Top set: powtórzenia'), '2-4');
      await tester.enterCell(
        'W drodze do top setu, seria 1: % top setu',
        '62,5',
      );
      await _tap(tester, find.byTooltip('Usuń: W drodze do top setu, seria 2'));
      await chooseReserve(tester, 'Top set', 'RIR 1', 'do upadku (AMRAP)');
      await _tap(tester, find.text('Zapisz'));

      final exercise = await saved() as StrengthExercise;
      expect(exercise.reps, IntRange(2, 4));
      expect(exercise.rest, const Duration(minutes: 3));
      expect(exercise.tracksWeight, isTrue);
      final pyramid = exercise.pattern! as Pyramid;
      expect(pyramid.before.map((set) => set.share), [0.625, 0.9]);
      expect(pyramid.isTopAmrap, isTrue);
      expect(pyramid.after.map((set) => set.reserve), [2, 2]);
      expect(
        find.textContaining(keepUnits('8 × 62,5%, 3 × 90%')),
        findsOneWidget,
      );
    });

    testWidgets('RIR wybiera się do 5, a wyższy z planu też jest na liście', (
      tester,
    ) async {
      await open(
        tester,
        exercises: [
          _pyramid(before: [_row(8, 0.5, rir: 7)], after: [_row(8, 0.8)]),
        ],
      );
      await _tap(tester, find.text('Przysiad'));
      Future<List<String>> choices(String label) async {
        await _tap(tester, find.byTooltip(label));
        final all = [
          for (var reserve = 0; reserve < 10; reserve++) 'RIR $reserve',
        ].where((name) => find.text(name).evaluate().isNotEmpty).toList();
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        return all;
      }

      expect(await choices('Po top secie, seria 1: bez RIR'), [
        for (var reserve = 0; reserve <= 5; reserve++) 'RIR $reserve',
      ]);
      expect(await choices('W drodze do top setu, seria 1: RIR 7'), [
        for (var reserve = 0; reserve <= 7; reserve++) 'RIR $reserve',
      ]);
    });

    testWidgets('do pełnej piramidy nie da się nic dodać', (tester) async {
      // Siedemnaście serii w drodze, top set i jedna lżejsza to o jedną mniej
      // niż najwięcej.
      await open(
        tester,
        exercises: [
          _pyramid(
            before: [for (var set = 0; set < 17; set++) _row(5, 0.5)],
            after: [_row(8, 0.8)],
          ),
        ],
      );
      await _tap(tester, find.text('Przysiad'));
      final label = find.bySemanticsLabel('Dodaj serię: po top secie');
      TextButton add() => tester.widget(
        find
            .ancestor(
              of: label,
              matching: find.byWidgetPredicate((w) => w is TextButton),
            )
            .first,
      );
      expect(add().enabled, isTrue);
      await _tap(tester, label);
      expect(add().enabled, isFalse);
    });

    testWidgets('nowa seria bierze RIR sąsiedniej i czeka na liczby', (
      tester,
    ) async {
      await open(tester);
      await addSpecial(tester, 'Piramida');
      final add = find.bySemanticsLabel('Dodaj serię: po top secie');
      await _tap(tester, add);
      await _tap(tester, find.text('Zapisz'));
      expect(find.text('Np. 8 albo 6-8.'), findsOneWidget);
      expect(find.text('Od 10 do 100%.'), findsOneWidget);

      await tester.enterCell('Po top secie, seria 3: powtórzenia', '15');
      await tester.enterCell('Po top secie, seria 3: % top setu', '70');
      expect(find.text('Np. 8 albo 6-8.'), findsNothing);
      await _tap(tester, find.text('Zapisz'));
      final pyramid = (await saved() as StrengthExercise).pattern! as Pyramid;
      expect(pyramid.after.last, _row(15, 0.7, rir: 2));
    });

    testWidgets('rysunek pokazuje kształt i czeka na brakujący procent', (
      tester,
    ) async {
      await open(tester);
      await addSpecial(tester, 'Piramida');
      PyramidShape shape() => tester.widget(find.byType(PyramidShape));
      expect(shape().shares, [0.6, 0.75, 0.9, 1, 0.9, 0.8]);
      expect(shape().topIndex, 3);
      await tester.enterCell('Po top secie, seria 1: % top setu', '');
      expect(shape().shares[4], isNull);
    });

    testWidgets('serie zmieniają kolejność przez przesunięcie', (tester) async {
      await open(tester);
      await addSpecial(tester, 'Piramida');
      final handles = find.byIcon(Icons.drag_handle_rounded);
      await tester.ensureVisible(handles.first);
      await tester.pumpAndSettle();
      await tester.drag(handles.first, const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(tester.textIn('W drodze do top setu, seria 1: % top setu'), '75');
    });

    testWidgets('zmiana w bloku zaczyna od bieżącej piramidy', (tester) async {
      await open(tester, exercises: [_pyramid()], weeks: 4);
      await _tap(tester, find.text('Przysiad'));
      await _tap(tester, find.text('Dodaj zmianę'));
      expect(find.text('Zmiana w bloku'), findsOneWidget);
      await _tap(tester, find.byTooltip('Tydzień później'));
      await tester.enterCell('Top set: powtórzenia', '1-3');
      await _tap(tester, find.text('Zapisz').last);
      expect(find.text('Od tygodnia 3'), findsOneWidget);
      expect(find.textContaining('5 × 75% + 1–3 powt.'), findsOneWidget);

      // Kolejna zmiana zaczyna od poprzedniej, a nie od pierwszego tygodnia.
      await _tap(tester, find.text('Dodaj zmianę'));
      expect(tester.textIn('Top set: powtórzenia'), '1-3');
      await _tap(tester, find.byTooltip('Zamknij bez zapisu').last);
      await _tap(tester, find.text('Zapisz'));
      final blocks = (await plans.loadAll()).single.blocks;
      final exercise = blocks.single.workouts.single
          .exercisesIn(WorkoutPhase.main)
          .single;
      expect(exercise.changes.single.fromWeek, 3);
      expect(exercise.inWeek(3).prescriptionParts[1], '1–3 powt.');
    });

    testWidgets('suma powtórzeń ma dwa pola, RIR i tempo', (tester) async {
      await open(tester);
      await addSpecial(tester, 'Suma powtórzeń');
      expect(find.text('Asystent progresji'), findsNothing);
      await tester.enterText(_field('Suma powtórzeń'), '40');
      await tester.enterText(_field('Najwyżej serii'), '5');
      await tester.enterText(_field('RIR'), '1');
      await tester.enterText(_field('Tempo'), '20x1');
      await _tap(tester, find.text('Zapisz'));
      final exercise = await saved() as RepTotalExercise;
      expect((exercise.total, exercise.sets), (40, 5));
      expect(exercise.reserveTargets, [1]);
      expect(exercise.tempo.toString(), '20x1');
      expect(
        find.textContaining(keepUnits('40 powt. w maks. 5 seriach')),
        findsOneWidget,
      );

      await _tap(tester, find.text('Przysiad'));
      expect(
        tester.widget<TextField>(_field('Najwyżej serii')).controller!.text,
        '5',
      );
    });

    testWidgets('suma mniejsza niż liczba serii ma własny błąd', (
      tester,
    ) async {
      await open(tester);
      await addSpecial(tester, 'Suma powtórzeń');
      await tester.enterText(_field('Suma powtórzeń'), '3');
      await _tap(tester, find.text('Zapisz'));
      expect(
        find.textContaining('suma powtórzeń musi wynosić od liczby serii'),
        findsOneWidget,
      );
    });

    testWidgets('w kolejnych tygodniach suma rośnie razem z limitem', (
      tester,
    ) async {
      await open(tester, exercises: [_total()], weeks: 4);
      await _tap(tester, find.text('Wiosłowanie'));
      await _tap(tester, find.text('Dodaj zmianę'));
      final dialog = find.byType(AlertDialog);
      await tester.enterText(
        find.descendant(of: dialog, matching: _field('Suma powtórzeń')),
        '36',
      );
      await _tap(
        tester,
        find.descendant(of: dialog, matching: find.text('Zapisz')),
      );
      expect(find.text('36 powt. w maks. 4 seriach'), findsOneWidget);
    });

    testWidgets('formularz piramidy mieści się na wąskim telefonie', (
      tester,
    ) async {
      await open(tester, size: const Size(320, 640));
      await _tap(tester, find.text('Specjalistyczne'));
      await tester.scrollUntilVisible(
        find.text('Piramida'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await _tap(tester, find.text('Piramida'));
      expect(tester.takeException(), isNull);
    });
  });

  group('trening', () {
    late WorkoutSession session;
    late FakeHistoryRepository history;

    Future<void> open(
      WidgetTester tester,
      List<Exercise> exercises, {
      List<CompletedWorkout> past = const [],
      double? bodyWeightKg,
      Size size = _phone,
    }) async {
      await _usePhone(tester, size);
      history = FakeHistoryRepository()..saved.addAll(past);
      session = WorkoutSession(
        workout: Workout(name: 'A', mainExercises: exercises),
        startedAt: DateTime(2026, 12, 25, 12),
      );
      if (bodyWeightKg != null) session.setBodyWeight(bodyWeightKg);
      await tester.pumpWidget(
        MaterialApp(
          home: SessionScreen(session: session, history: history),
        ),
      );
      await tester.pumpAndSettle();
    }

    String textIn(WidgetTester tester, String label) =>
        tester.widget<TextField>(_number(label)).controller!.text;

    Future<void> enter(WidgetTester tester, String label, String text) async {
      await tester.ensureVisible(_number(label));
      await tester.enterText(_number(label), text);
      await tester.pumpAndSettle();
    }

    Future<void> save(WidgetTester tester, [String button = 'Zapisz serię']) =>
        _tap(tester, find.text(button));

    /// Tekst z listy serii, w której liczba nie odrywa się od jednostki.
    Finder inCard(String text) => find.descendant(
      of: find.byType(PyramidCard),
      matching: find.text(keepUnits(text)),
    );

    testWidgets('ciężar top setu wypełnia całą piramidę', (tester) async {
      await open(tester, [_pyramid()]);
      expect(
        find.textContaining(keepUnits('4 serie, top set 3–5 powt.')),
        findsOneWidget,
      );
      expect(find.text('Seria 1 z 4 · ${noBreak('w górę')}'), findsOneWidget);
      expect(
        find.text([noBreak('5 powt.'), noBreak('75% top setu')].join(' · ')),
        findsOneWidget,
      );
      expect(inCard('5 powt.'), findsOneWidget);

      await enter(tester, 'Ciężar top setu', '100');
      expect(textIn(tester, 'Ciężar (kg)'), '75');
      expect(inCard('5 powt. × 75 kg'), findsOneWidget);
      expect(inCard('3–5 powt. × 100 kg'), findsOneWidget);
      expect(inCard('6–8 powt. × 90 kg'), findsOneWidget);
      expect(inCard('10–12 powt. × 80 kg'), findsOneWidget);
      expect(inCard('80% · RIR 2'), findsOneWidget);
      expect(inCard('top set · RIR 1'), findsOneWidget);
      // Bieżąca seria ma znak zamiast numeru.
      expect(
        ['1', '2', '3', '4', '5'].where((n) => inCard(n).evaluate().isNotEmpty),
        ['2', '3', '4'],
      );
    });

    testWidgets('rysunek wyróżnia bieżącą serię i te zrobione', (tester) async {
      await open(tester, [_pyramid(rest: Duration.zero)]);
      List<Color> bars() => [
        for (final bar in tester.widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(PyramidShape),
            matching: find.byType(DecoratedBox),
          ),
        ))
          (bar.decoration as BoxDecoration).color!,
      ];
      final colors = Theme.of(tester.element(find.byType(PyramidShape)))
          .colorScheme;
      final (done, now) = (colors.secondary, colors.primary);
      final [first, ...rest] = bars();
      expect(first, now);
      expect(rest.toSet(), hasLength(1));
      expect(rest, isNot(contains(now)));

      await enter(tester, 'Ciężar top setu', '100');
      await save(tester);
      expect(bars().take(2), [done, now]);
      expect(bars().skip(2), rest.skip(1));
    });

    testWidgets('lżejsze serie liczą się z tego, co wyszło', (tester) async {
      await open(tester, [_pyramid(rest: const Duration(minutes: 3))]);
      await enter(tester, 'Ciężar top setu', '100');
      await save(tester);
      // Już w przerwie widać ciężar następnej serii.
      expect(
        find.descendant(
          of: find.byType(RestView),
          matching: find.text('Seria 2 z 4 · 3–5 powt. · RIR 1 · 100 kg'),
        ),
        findsOneWidget,
      );
      await _tap(tester, find.text('Pomiń'));
      expect(find.text('Seria 2 z 4 · ${noBreak('top set')}'), findsOneWidget);
      expect(textIn(tester, 'Ciężar (kg)'), '100');
      await enter(tester, 'Ciężar (kg)', '110');
      await save(tester);
      await _tap(tester, find.text('Pomiń'));
      expect(textIn(tester, 'Ciężar (kg)'), '100');
      expect(textIn(tester, 'Powtórzenia'), '6');
      expect(inCard('3 powt. × 110 kg'), findsOneWidget);
      expect(inCard('10–12 powt. × 87,5 kg'), findsOneWidget);
    });

    testWidgets('ciężar top setu zmienia się także po pierwszej serii', (
      tester,
    ) async {
      await open(tester, [
        _pyramid(before: [_row(8, 0.6), _row(5, 0.75)]),
      ]);
      await enter(tester, 'Ciężar top setu', '100');
      await save(tester);
      expect(textIn(tester, 'Ciężar (kg)'), '75');
      await enter(tester, 'Ciężar top setu', '120');
      expect(textIn(tester, 'Ciężar (kg)'), '90');
      await save(tester);
      // Przy samym top secie ciężar wpisuje się już w formularzu.
      expect(_number('Ciężar top setu'), findsNothing);
      expect(textIn(tester, 'Ciężar (kg)'), '120');
    });

    testWidgets('bez podanego top setu wynika on z pierwszej serii', (
      tester,
    ) async {
      await open(tester, [
        _pyramid(before: [_row(8, 0.6), _row(5, 0.75)]),
      ]);
      await enter(tester, 'Ciężar (kg)', '60');
      await save(tester);
      expect(textIn(tester, 'Ciężar (kg)'), '75');
      expect(inCard('6–8 powt. × 90 kg'), findsNothing);
    });

    testWidgets('w lekkiej serii RIR sięga „5+”, a AMRAP-u nie ma', (
      tester,
    ) async {
      await open(tester, [_pyramid()]);
      expect(find.text('Do upadku (AMRAP)'), findsNothing);
      await _tap(tester, find.byTooltip('RIR 5+'));
      await save(tester);
      expect(session.resultsFor(0).single.reserve, 5);
      expect(find.byTooltip('RIR 5+'), findsNothing);
      expect(find.byTooltip('RIR 1 (cel)'), findsOneWidget);
      expect(find.text('Do upadku (AMRAP)'), findsOneWidget);
    });

    testWidgets('cofnięta seria wraca do poprawienia', (tester) async {
      await open(tester, [_pyramid()]);
      await enter(tester, 'Ciężar top setu', '100');
      await save(tester);
      expect(inCard('5 powt. × 75 kg'), findsOneWidget);
      expect(find.byTooltip('Cofnij serię'), findsOneWidget);
      await _tap(tester, find.byTooltip('Cofnij serię'));
      expect(session.resultsFor(0), isEmpty);
      expect(find.text('Seria 1 z 4 · ${noBreak('w górę')}'), findsOneWidget);
    });

    testWidgets('poprzedni top set podpowiada dzisiejszy, z powodem', (
      tester,
    ) async {
      final exercise = _pyramid();
      await open(
        tester,
        [exercise],
        past: [
          _done(22, exercise, [
            _set(5, 75),
            _set(5, 100, rir: 1),
            _set(6, 90, rir: 2),
            _set(10, 80, rir: 2),
          ]),
        ],
      );
      expect(textIn(tester, 'Ciężar top setu'), '102,5');
      expect(
        find.text('+2,5 kg: poprzednio top set na górze zakresu'),
        findsOneWidget,
      );
      expect(textIn(tester, 'Ciężar (kg)'), '77,5');
      expect(
        find.text(keepUnits('Poprzednio (22 gru): 5 powt. × 75 kg')),
        findsOneWidget,
      );
      await save(tester);
      expect(
        find.text('+2,5 kg: poprzednio top set na górze zakresu'),
        findsOneWidget,
      );
    });

    testWidgets('każda strona ma swój wiersz', (tester) async {
      await open(tester, [_pyramid(perSide: true)]);
      await enter(tester, 'Ciężar top setu', '20');
      await save(tester, 'Zapisz lewą stronę');
      expect(inCard('lewa'), findsOneWidget);
      await save(tester, 'Zapisz prawą stronę');
      expect(inCard('prawa'), findsOneWidget);
      expect(find.byTooltip('Cofnij serię'), findsOneWidget);
    });

    testWidgets('po ostatniej serii zostaje sama piramida', (tester) async {
      await open(tester, [_pyramid()]);
      for (var set = 0; set < 4; set++) {
        await save(tester);
      }
      expect(session.isComplete, isTrue);
      expect(find.text('Zapisz serię'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(PyramidCard),
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsNWidgets(4),
      );
      // Zrobiony trening zamyka się bez pytania.
      await _tap(tester, find.text('Zakończ trening'));
      expect(find.text('Zakończyć trening?'), findsNothing);
    });

    testWidgets('suma mówi, ile zostało, i kończy się po jej zebraniu', (
      tester,
    ) async {
      await open(tester, [_total(rest: const Duration(minutes: 2))]);
      expect(
        find.text(keepUnits('30 powt. w maks. 4 seriach')),
        findsOneWidget,
      );
      expect(find.text('Seria 1 · zostało 30 z 30 powt.'), findsOneWidget);
      expect(textIn(tester, 'Powtórzenia'), '8');
      await enter(tester, 'Powtórzenia', '14');
      await enter(tester, 'Ciężar (kg)', '60');
      await save(tester);
      expect(
        find.text('Seria 2 · zostało 16 z 30 powt. · 60 kg'),
        findsNothing,
      );
      expect(find.text('Seria 2 · zostało 16 z 30 powt.'), findsOneWidget);
      await _tap(tester, find.text('Pomiń'));
      // Pasek rośnie z powtórzeniami: 14 zrobionych i 16, które zostały.
      final parts = find.descendant(
        of: find.byType(RepTotalBar),
        matching: find.byType(DecoratedBox),
      );
      expect(parts, findsNWidgets(2));
      final (done, left) = (
        tester.getSize(parts.first),
        tester.getSize(parts.last),
      );
      expect(done.height, 8);
      expect(done.width / left.width, moreOrLessEquals(14 / 16));
      expect(textIn(tester, 'Powtórzenia'), '6');
      await enter(tester, 'Powtórzenia', '16');
      await save(tester);
      expect(session.isStepComplete(0), isTrue);
      expect(find.text('Zapisz serię'), findsNothing);
      await _tap(tester, find.text('Zakończ trening'));
      expect(find.text('Zakończyć trening?'), findsNothing);
    });

    testWidgets('po limicie serii mówi, że ciężar zostaje', (tester) async {
      await open(tester, [_total(total: 20, sets: 2)]);
      await enter(tester, 'Powtórzenia', '8');
      await save(tester);
      const note =
          'Limit 2 serii już minął, więc następnym razem ciężar zostaje';
      expect(find.text(note), findsNothing);
      await enter(tester, 'Powtórzenia', '7');
      await save(tester);
      expect(find.text(note), findsOneWidget);
      expect(textIn(tester, 'Powtórzenia'), '5');
    });

    testWidgets('zaczyna od powtórzeń z poprzedniego razu', (tester) async {
      await open(
        tester,
        [_total()],
        past: [
          _done(22, _total(), [_set(12, 60), _set(10, 60), _set(8, 60)]),
        ],
      );
      expect(textIn(tester, 'Powtórzenia'), '12');
      expect(textIn(tester, 'Ciężar (kg)'), '62,5');
      expect(
        find.text('+2,5 kg: poprzednio cała suma w limicie serii'),
        findsOneWidget,
      );
    });

    testWidgets('strony kończą w różnej liczbie serii', (tester) async {
      await open(tester, [_total(total: 10, sets: 2, perSide: true)]);
      await enter(tester, 'Powtórzenia', '10');
      await save(tester, 'Zapisz lewą stronę');
      expect(textIn(tester, 'Powtórzenia'), '10');
      await enter(tester, 'Powtórzenia', '7');
      await save(tester, 'Zapisz prawą stronę');
      expect(
        find.text('Seria 2 · zostało 3 z 10 powt. · prawa strona'),
        findsOneWidget,
      );
      await save(tester, 'Zapisz prawą stronę');
      expect(session.isComplete, isTrue);
    });

    testWidgets('mieści się na wąskim telefonie', (tester) async {
      await open(tester, [
        _pyramid(before: [_row(8, 0.6), _row(5, 0.75)]),
      ], size: const Size(320, 568));
      await enter(tester, 'Ciężar top setu', '102,5');
      await save(tester);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await open(tester, [_total()], size: const Size(320, 568));
      expect(tester.takeException(), isNull);
    });
  });
}
