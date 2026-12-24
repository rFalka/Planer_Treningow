import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/endurance_equipment.dart';
import 'package:planer_treningow/domain/endurance_result.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/stair_machine.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';
import 'package:planer_treningow/ui/widgets/protocol_player.dart';

import '../endurance.dart';
import 'cells.dart';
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

/// Duże pole z przyciskami − i +.
Finder _number(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is NumberField && widget.label == label,
  ),
  matching: find.byType(TextField),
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

  /// Dolny pasek i segmenty na górze mają czasem te same nazwy.
  Future<void> openTab(WidgetTester tester, String text) => tap(
    tester,
    find.descendant(of: find.byType(NavigationBar), matching: find.text(text)),
  );

  /// Przewija listę, której koniec powstaje dopiero po przewinięciu.
  Future<void> scrollToText(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.text(text),
      80,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tapText(tester, text);
  }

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

    testWidgets('protokół układa się z komórek', (tester) async {
      await openForm(tester);
      await enter(tester, 'Nazwa ćwiczenia', 'Interwały');
      await tapText(tester, 'Wioślarz');
      expect(_field('Nachylenie w % (opcjonalnie)'), findsNothing);
      await tapText(tester, 'Dodaj element rozgrzewki');
      await tester.enterCell('Rozgrzewka 1: długość', '5');
      await tapText(tester, 'Dodaj element rozgrzewki');
      await tester.enterCell('Rozgrzewka 2: długość', '1');
      await tester.chooseIntensity('Rozgrzewka 2', 'Z4');
      await tester.addPart('Interwały na dystans');
      await tester.enterCell('Interwały', '4');
      await tester.enterCell('Wysiłek: długość', '500');
      await tapText(tester, 'Dodaj element rozchodzenia');
      await tester.enterCell('Rozchodzenie 1: długość', '5');
      // Podgląd liczy cały trening.
      expect(find.text('Razem 17 min + 2 km'), findsOneWidget);
      await enter(tester, 'Wskazówki (opcjonalnie)', '- Równe tempo.');
      await tapText(tester, 'Zapisz');

      final exercise = await saved();
      expect(exercise.equipment, EnduranceEquipment.rower);
      expect(exercise.goal, '4 × 500 m, przerwa 2 min');
      expect(
        exercise.protocol.outline,
        '5 min Z2 → 1 min Z4 → 4 × 500 m, przerwa 2 min → 5 min Z1',
      );
      expect(exercise.notes, ['Równe tempo.']);
      expect(
        find.textContaining(keepUnits('4 × 500 m, przerwa 2 min')),
        findsOneWidget,
      );
      expect(find.text('Wioślarz'), findsOneWidget);
    });

    testWidgets('tabela z PDF rozchodzi się po komórkach', (tester) async {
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
      // Tekst, którego nie da się odczytać, też zostaje w oknie do poprawki.
      await tester.enterText(field, 'Warm-up: 6 minutes szybko\nWeek 1: 5 min');
      await tapText(tester, 'Wczytaj');
      expect(find.textContaining('Nie rozumiem „szybko”'), findsOneWidget);
      await tester.enterText(field, _table);
      await tapText(tester, 'Wczytaj');
      expect(dialog, findsNothing);
      expect(
        find.text('Tygodnie spoza tego bloku się nie zapiszą: 5.'),
        findsOneWidget,
      );
      expect(tester.textIn('Rozgrzewka 1: długość'), '6');
      expect(tester.textIn('Interwały'), '6');
      expect(find.text('Tydzień 1: razem 38 min'), findsOneWidget);
      await tap(tester, find.bySemanticsLabel('Tydzień 2, ze zmianą'));
      expect(tester.textIn('Interwały'), '8');
      expect(tester.textIn('Przerwa: długość'), '2:30');
      expect(find.text('Tydzień 2: razem 49 min 30 s'), findsOneWidget);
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

      // Zapisane ćwiczenie wraca do komórek w tej samej postaci.
      await tapText(tester, 'VO2max');
      expect(tester.textIn('Interwały'), '6');
      await tap(tester, find.bySemanticsLabel('Tydzień 4'));
      expect(tester.textIn('Interwały'), '8');
      expect(find.textContaining('Tak jak w tygodniu 2'), findsOneWidget);
      await tapText(tester, 'Zapisz');
      final again = await saved();
      expect(again.protocol, exercise.protocol);
      expect(again.changes, hasLength(1));
      expect(again.inWeek(3).goal, exercise.inWeek(3).goal);
    });

    testWidgets('wklejony protokół bez rozgrzewki zostawia wpisaną', (
      tester,
    ) async {
      await openForm(tester);
      await tapText(tester, 'Dodaj element rozgrzewki');
      await tester.enterCell('Rozgrzewka 1: długość', '5');
      await tapText(tester, 'Wklej protokół z PDF');
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'AirBike: 4 x 4 min, 3 min Z1',
      );
      await tapText(tester, 'Wczytaj');
      expect(find.text('Razem 30 min'), findsOneWidget);
    });

    testWidgets('błąd jest przy komórce, a protokół się nie zapisuje', (
      tester,
    ) async {
      await openForm(tester, weeks: 4);
      await enter(tester, 'Nazwa ćwiczenia', 'Test');
      await tapText(tester, 'Inny');
      await tapText(tester, 'Zapisz');
      expect(find.text('Dodaj co najmniej jeden wysiłek.'), findsOneWidget);
      expect(find.text('Wpisz nazwę sprzętu.'), findsOneWidget);
      await enter(tester, 'Nazwa sprzętu', 'Orbitrek');

      await tester.addPart('Ciągły wysiłek');
      await tester.enterCell('Wysiłek: długość', '');
      await tapText(tester, 'Zapisz');
      expect(find.text('Wpisz długość.'), findsOneWidget);
      // Poprawiona komórka od razu traci błąd.
      await tester.enterCell('Wysiłek: długość', '20');
      expect(find.text('Wpisz długość.'), findsNothing);

      // Błąd w tygodniu, którego nie widać, przełącza na ten tydzień.
      await tap(tester, find.bySemanticsLabel('Tydzień 3'));
      await tester.enterCell('Wysiłek: długość', '');
      await tap(tester, find.bySemanticsLabel('Tydzień 1'));
      await tapText(tester, 'Zapisz');
      expect(find.text('Wpisz długość.'), findsOneWidget);
      expect(find.textContaining('Zmiana od tygodnia 3'), findsOneWidget);
      await tapText(tester, 'Usuń zmianę');
      await tapText(tester, 'Zapisz');
      final exercise = await saved();
      expect(exercise.equipmentLabel, 'Orbitrek');
      expect(exercise.goal, '20 min 70% HRmax');
      expect(exercise.changes, isEmpty);
    });

    testWidgets('zapis przewija do pierwszego błędu od góry', (tester) async {
      screen = const Size(412, 640);
      await openForm(tester);
      await enter(tester, 'Nazwa ćwiczenia', 'Test');
      await tester.addPart('Ciągły wysiłek');
      await tester.enterCell('Wysiłek: długość', '');
      // Rozgrzewka powstaje później, ale stoi wyżej.
      await tapText(tester, 'Dodaj element rozgrzewki');
      await tapText(tester, 'Dodaj element rozchodzenia');
      await tapText(tester, 'Zapisz');
      expect(find.text('Wpisz długość.'), findsNWidgets(3));
      final first = tester.getRect(cell('Rozgrzewka 1: długość'));
      expect(first.top, inInclusiveRange(0, screen.height / 3));
    });

    testWidgets('niezapisany protokół nie ginie bez pytania', (tester) async {
      await openForm(tester);
      await tester.addPart('Równe interwały');
      await tapTooltip(tester, 'Zamknij bez zapisu');
      expect(find.text('Odrzucić zmiany?'), findsOneWidget);
      await tapText(tester, 'Wróć do edycji');
      expect(tester.textIn('Interwały'), '6');
      await tapTooltip(tester, 'Zamknij bez zapisu');
      await tapText(tester, 'Odrzuć');
      expect(find.text('Równe interwały'), findsNothing);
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

  group('trening', () {
    final intervals = endurance(
      '2 × 20 s Z4, 10 s Z1',
      warmUp: '30 s Z2',
      coolDown: '10 s Z1',
      incline: 5,
      notes: const ['Równe tempo.'],
    );

    Future<void> openSession(
      WidgetTester tester, [
      List<Exercise>? exercises,
    ]) async {
      await openApp(tester, plan: _plan(exercises ?? [intervals]));
      await tapTooltip(tester, 'Rozpocznij: Bieganie');
    }

    /// Przesuwa zegar, a nie czeka na koniec animacji: odliczanie odświeża
    /// ekran bez końca.
    Future<void> wait(WidgetTester tester, int seconds) async {
      for (var tenth = 0; tenth < seconds * 10; tenth++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> press(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pump();
      await tester.tap(finder);
      await tester.pump(const Duration(milliseconds: 400));
    }

    EnduranceResult result() =>
        history.saved.single.logs.single.results.single as EnduranceResult;

    testWidgets('odcinki zmieniają się same, a na koniec wpisuje się wynik', (
      tester,
    ) async {
      settings = settings.withHeartRateZones(HeartRateZones.fromMax(190));
      await openSession(tester);
      expect(
        find.text(keepUnits('2 × 20 s Z4, przerwa 10 s Z1')),
        findsOneWidget,
      );
      expect(find.text('Podaj tętno maksymalne'), findsNothing);
      await press(tester, find.text('Zacznij protokół'));
      expect(find.text('Rozgrzewka'), findsOneWidget);
      expect(find.textContaining('114–133'), findsOneWidget);
      expect(find.text('Równe tempo.'), findsOneWidget);

      await wait(tester, 30);
      expect(find.text('Interwał 1 z 2'), findsOneWidget);
      expect(find.textContaining('152–171'), findsOneWidget);
      await wait(tester, 20);
      expect(find.text('Przerwa'), findsOneWidget);
      await wait(tester, 45);
      await tester.pumpAndSettle();
      expect(find.byType(ProtocolPlayer), findsNothing);
      expect(find.textContaining('Zrobione: 1 min 30 s'), findsOneWidget);

      await tester.enterText(_number('Prędkość (km/h)'), '12,5');
      await tapTooltip(tester, 'RPE 8: ciężko');
      await tapText(tester, 'Zapisz wynik');
      expect(
        find.text(keepItems('1 min 30 s · 12,5 km/h · 5% · RPE 8')),
        findsOneWidget,
      );

      // Wynik można poprawić bez powtarzania odcinków.
      await tapTooltip(tester, 'Popraw wynik');
      await tester.enterText(_number('Prędkość (km/h)'), '99');
      await tapText(tester, 'Zapisz wynik');
      expect(find.text('Prędkość (km/h): podaj od 0,5 do 45.'), findsOneWidget);
      await tester.enterText(_number('Prędkość (km/h)'), '13');
      await tapText(tester, 'Zapisz wynik');
      await tapText(tester, 'Zakończ trening');
      expect(find.text('Trening ukończony'), findsOneWidget);
      // Protokół nie udaje serii.
      expect(find.text('Serie'), findsNothing);
      expect(result().output, 13);
      expect(result().effort, 8);
      expect(result().laps, hasLength(5));
    });

    testWidgets('przy zmiennym tempie widać powtórzenie i co będzie potem', (
      tester,
    ) async {
      settings = settings.withThresholdPower(200);
      await openSession(tester, [
        endurance(
          '2 × (3 × (20 s 60% FTP + 10 s na maksa)), między seriami 30 s Z1',
          warmUp: '',
          coolDown: '',
        ),
      ]);
      await press(tester, find.text('Zacznij protokół'));
      expect(find.text('Interwał 1 z 2'), findsOneWidget);
      expect(find.text('Powtórzenie 1 z 3'), findsOneWidget);
      expect(find.text('60% FTP'), findsOneWidget);
      expect(find.text('120 W'), findsOneWidget);
      expect(find.text('Potem'), findsOneWidget);
      expect(find.text(noBreak('Wysiłek 10 s')), findsOneWidget);
      expect(find.text(noBreak('na maksa')), findsOneWidget);

      await wait(tester, 31);
      expect(find.text('Interwał 1 z 2'), findsOneWidget);
      expect(find.text('Powtórzenie 2 z 3'), findsOneWidget);
      await wait(tester, 50);
      expect(find.text(noBreak('Przerwa 30 s')), findsOneWidget);
      await wait(tester, 40);
      expect(find.text('Interwał 2 z 2'), findsOneWidget);
      expect(find.text('Powtórzenie 1 z 3'), findsOneWidget);
      await wait(tester, 80);
      expect(find.text('To ostatni odcinek'), findsOneWidget);
    });

    testWidgets('bez mocy progowej prowadzi do jej wpisania', (tester) async {
      await openSession(tester, [endurance('20 min 90% FTP', warmUp: '')]);
      await tapText(tester, 'Podaj moc progową (FTP)');
      final field = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, '20');
      await tapText(tester, 'Zapisz');
      expect(find.text('Moc progowa: podaj od 50 do 700 W.'), findsOneWidget);
      await tester.enterText(field, '250');
      await tapText(tester, 'Zapisz');
      expect(savedSettings.value.thresholdPower, 250);
      expect(find.text('Podaj moc progową (FTP)'), findsNothing);
      await press(tester, find.text('Zacznij protokół'));
      expect(find.text('225 W'), findsOneWidget);
    });

    testWidgets('pauza, następny i powtórzenie odcinka', (tester) async {
      await openSession(tester);
      await press(tester, find.text('Zacznij protokół'));
      await wait(tester, 10);
      await press(tester, find.byTooltip('Pauza'));
      await wait(tester, 60);
      expect(find.text('Rozgrzewka'), findsOneWidget);
      expect(find.text('Pauza'), findsOneWidget);
      await press(tester, find.byTooltip('Wznów'));
      await press(tester, find.byTooltip('Następny odcinek'));
      expect(find.text('Interwał 1 z 2'), findsOneWidget);
      await wait(tester, 10);
      await press(tester, find.byTooltip('Od początku odcinka'));
      await wait(tester, 15);
      expect(find.text('Interwał 1 z 2'), findsOneWidget);
      await press(tester, find.text('Zakończ wcześniej'));
      await tapText(tester, 'Zakończ');
      await tapText(tester, 'Zapisz wynik');
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    });

    testWidgets('odcinek na dystans kończy dotknięcie', (tester) async {
      await openSession(tester, [
        endurance(
          '2 × 500 m, 10 s',
          equipment: EnduranceEquipment.rower,
          warmUp: '',
          coolDown: '',
        ),
      ]);
      await press(tester, find.text('Zacznij protokół'));
      expect(find.text('500 m'), findsOneWidget);
      await wait(tester, 100);
      expect(find.text('Interwał 1 z 2'), findsOneWidget);
      expect(find.text('1:40'), findsOneWidget);
      await press(tester, find.text('Odcinek zrobiony'));
      expect(find.text('Przerwa'), findsOneWidget);
      await wait(tester, 11);
      await press(tester, find.text('Odcinek zrobiony'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(Card),
          matching: find.byType(TextField),
        ),
        '1:58,5',
      );
      await tapText(tester, 'Zapisz wynik');
      expect(find.textContaining(noBreak('1:58,5/500 m')), findsOneWidget);
    });

    testWidgets('wyjście w trakcie zapisuje zrobione odcinki', (tester) async {
      await openSession(tester);
      await press(tester, find.text('Zacznij protokół'));
      await wait(tester, 35);
      await press(tester, find.byTooltip('Zakończ trening'));
      await wait(tester, 1);
      expect(
        find.textContaining('Protokół zapisze się z odcinkami'),
        findsOneWidget,
      );
      // Protokół nie jest serią, więc serii tu nie ma.
      expect(find.textContaining('Zapisane serie'), findsNothing);
      await tapText(tester, 'Zakończ i zapisz');
      expect(find.text('Trening ukończony'), findsOneWidget);
      expect(result().laps, hasLength(2));
      expect(result().output, isNull);
    });

    testWidgets('po zamknięciu aplikacji protokół biegnie dalej', (
      tester,
    ) async {
      await openSession(tester);
      await press(tester, find.text('Zacznij protokół'));
      await wait(tester, 5);
      expect(history.unfinishedJson, isNotNull);

      // Nowe uruchomienie aplikacji po 30 sekundach.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
      await openApp(tester, plan: _plan([intervals]));
      expect(find.text('Niedokończony trening'), findsOneWidget);
      await tester.tap(find.text('Wróć do treningu'));
      await wait(tester, 1);
      expect(find.text('Interwał 1 z 2'), findsOneWidget);
      await wait(tester, 60);
      await tester.pumpAndSettle();
      expect(find.textContaining('Zrobione: 1 min 30 s'), findsOneWidget);
    });

    /// Zamyka aplikację w trakcie protokołu i wybiera „Zakończ i zapisz”.
    Future<void> killAndSave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(hours: 2));
      await openApp(tester);
      await tapText(tester, 'Zakończ i zapisz');
    }

    testWidgets('długi odcinek zapisuje się też w trakcie', (tester) async {
      await openSession(tester, [
        endurance('20 min', warmUp: '', coolDown: ''),
      ]);
      await press(tester, find.text('Zacznij protokół'));
      await wait(tester, 100);
      await killAndSave(tester);
      expect(find.text('Trening ukończony'), findsOneWidget);
      expect(result().time.inSeconds, inInclusiveRange(70, 101));
    });

    testWidgets('protokołu przerwanego od razu nie ma czym zapisać', (
      tester,
    ) async {
      await openSession(tester);
      await press(tester, find.text('Zacznij protokół'));
      await killAndSave(tester);
      expect(
        find.text('Zapisz przynajmniej jedną serię, żeby zakończyć trening.'),
        findsOneWidget,
      );
      expect(history.saved, isEmpty);
    });

    testWidgets('zaczęcie od nowa pyta o zrobione odcinki', (tester) async {
      await openSession(tester, [endurance('10 s', warmUp: '', coolDown: '')]);
      await press(tester, find.text('Zacznij protokół'));
      await wait(tester, 11);
      await tester.pumpAndSettle();
      await tapText(tester, 'Zacznij protokół od nowa');
      await tapText(tester, 'Wróć');
      expect(find.text('Zapisz wynik'), findsOneWidget);
      await tapText(tester, 'Zacznij protokół od nowa');
      await tapText(tester, 'Od nowa');
      expect(find.text('Zacznij protokół'), findsOneWidget);
      expect(history.unfinishedJson, isNull);
    });

    testWidgets('pokazuje poprzedni wynik i podpowiada jego wartość', (
      tester,
    ) async {
      history.saved.add(
        enduranceWorkout(
          endurance('3 × 10 s, 5 s'),
          clock.now().subtract(const Duration(days: 7)),
          output: 11,
          effort: 7,
        ),
      );
      await openSession(tester, [endurance('10 s', warmUp: '', coolDown: '')]);
      expect(find.textContaining(keepItems('11 km/h · RPE 7')), findsOneWidget);
      expect(
        find.textContaining('Protokół: 3 × 10 s, przerwa 5 s'),
        findsOneWidget,
      );
      await press(tester, find.text('Zacznij protokół'));
      await wait(tester, 11);
      await tester.pumpAndSettle();
      // Szara podpowiedź sama się nie zapisze.
      await tapText(tester, 'Zapisz wynik');
      expect(find.text(noBreak('10 s')), findsOneWidget);
      expect(find.textContaining(noBreak('11 km/h')), findsNothing);
    });

    testWidgets('schody zapisują maszynę z ustawień', (tester) async {
      settings = settings.withStairMachine(StairMachine.technogymClimb);
      await openSession(tester, [
        endurance(
          '10 s',
          equipment: EnduranceEquipment.stairs,
          warmUp: '',
          coolDown: '',
        ),
      ]);
      await press(tester, find.text('Zacznij protokół'));
      await wait(tester, 11);
      await tester.pumpAndSettle();
      await tester.enterText(_number('Poziom'), '8');
      await tester.enterText(
        _number('Kroki na minutę z ekranu (opcjonalnie)'),
        '82',
      );
      await tapText(tester, 'Zapisz wynik');
      await tapText(tester, 'Zakończ trening');
      expect(result().machine, StairMachine.technogymClimb);
      expect(result().stepsPerMinute, 82);
    });

    testWidgets('bez stref prowadzi do ich ustawienia', (tester) async {
      await openSession(tester);
      await tapText(tester, 'Podaj tętno maksymalne');
      await tester.enterText(
        find.descendant(
          of: find.byType(NumberField),
          matching: find.byType(TextField),
        ),
        '200',
      );
      await tester.pumpAndSettle();
      expect(find.text('160–180 ud./min'), findsOneWidget);
      await tapText(tester, 'Zapisz');
      expect(savedSettings.value.heartRateZones, HeartRateZones.fromMax(200));
      expect(find.text('Podaj tętno maksymalne'), findsNothing);
    });

    testWidgets('karta mówi, ile potrwa protokół, a nie „0 rozgrzewka”', (
      tester,
    ) async {
      await openApp(tester, plan: _plan([endurance('6 × 3 min, 3 min Z1')]));
      expect(find.text('49'), findsOneWidget);
      expect(find.text('minut'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(find.text('interwałów'), findsOneWidget);
      expect(find.text('rozgrzewka'), findsNothing);
    });

    testWidgets('mieści się na małym ekranie z dużym tekstem', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      screen = const Size(320, 568);
      settings = settings.withHeartRateZones(HeartRateZones.fromMax(190));
      await openSession(tester);
      await press(tester, find.text('Zacznij protokół'));
      await wait(tester, 31);
      expect(find.text('Interwał 1 z 2'), findsOneWidget);
      await wait(tester, 61);
      await tester.pumpAndSettle();
      await tapTooltip(tester, 'RPE 10: maksymalnie');
      await tapText(tester, 'Zapisz wynik');
      expect(find.textContaining(noBreak('RPE 10')), findsOneWidget);
    });

    testWidgets('podgląd pokazuje cały protokół', (tester) async {
      await openApp(tester, plan: _plan([intervals]));
      await tapText(tester, 'Bieganie');
      expect(find.text('Bieżnia · 5%'), findsOneWidget);
      expect(find.text(keepUnits('30 s Z2')), findsOneWidget);
      expect(find.text(keepUnits('1 min 30 s')), findsOneWidget);
    });
  });

  group('postępy', () {
    final monday = DateTime(2026, 12, 14, 18);

    List<CompletedWorkout> workouts() => [
      enduranceWorkout(
        endurance('6 × 2 min, 2 min Z1'),
        monday,
        output: 10,
        effort: 8,
      ),
      enduranceWorkout(
        endurance('8 × 2 min, 2 min Z1'),
        monday.add(const Duration(days: 7)),
        output: 10.5,
        incline: 10,
      ),
    ];

    void onWednesday(
      String name,
      Future<void> Function(WidgetTester tester) body,
    ) => testWidgets(
      name,
      (tester) => withClock(
        Clock.fixed(DateTime(2026, 12, 23, 12)),
        () => body(tester),
      ),
    );

    onWednesday('zakładka pojawia się z pierwszym protokołem', (tester) async {
      await openApp(tester);
      await openTab(tester, 'Postępy');
      expect(find.text('Wytrzymałość'), findsNothing);
      await history.add(workouts().first);
      await openTab(tester, 'Treningi');
      await openTab(tester, 'Postępy');
      expect(find.text('Wytrzymałość'), findsOneWidget);
      // W ćwiczeniach siłowych protokołu nie ma.
      await tapText(tester, 'Ćwiczenia');
      expect(find.text('Tu pojawią się ćwiczenia siłowe.'), findsOneWidget);
    });

    onWednesday('tydzień dzieli czas na intensywny i lekki', (tester) async {
      history.saved.addAll(workouts());
      await openApp(tester);
      await tapText(tester, 'Postępy');
      await tapText(tester, 'Wytrzymałość');
      expect(find.text('21–27 gru'), findsOneWidget);
      expect(
        find.textContaining('tempo docelowe): 18\u00A0min'),
        findsOneWidget,
      );
      expect(
        find.textContaining('279\u00A0m\u00A0w\u00A0górę'),
        findsOneWidget,
      );

      // Poprzedni tydzień wybiera się dotknięciem słupka.
      await tap(tester, find.bySemanticsLabel(RegExp('^14–20 gru: 38')));
      expect(find.text('14–20 gru'), findsOneWidget);
      expect(
        find.textContaining('tempo docelowe): 14\u00A0min'),
        findsOneWidget,
      );
      await tapText(tester, 'Dystans');
      expect(find.bySemanticsLabel('14–20 gru: 2 km'), findsOneWidget);
    });

    onWednesday('protokół ma wykres prędkości i listę treningów', (
      tester,
    ) async {
      history.saved.addAll(workouts());
      await openApp(tester);
      await tapText(tester, 'Postępy');
      await tapText(tester, 'Wytrzymałość');
      await tapText(tester, 'VO2max');
      expect(find.text('Ostatnio · 21 gru'), findsOneWidget);
      expect(find.text('10,5 km/h'), findsNWidgets(2));
      expect(find.text('Plan: 6 × 2 min, przerwa 2 min Z1'), findsOneWidget);
    });

    onWednesday('schody z ustawień są dla własnych wyników', (tester) async {
      settings = settings
          .withShowsClients(true)
          .withStairMachine(StairMachine.technogymClimb);
      final climbing = enduranceWorkout(
        endurance('10 min', name: 'Schody', equipment: .stairs),
        monday,
        output: 12,
      );
      history.saved.add(climbing);
      final client = Client(
        id: 'anna',
        name: 'Anna',
        senderIds: const {'telefon'},
        lastReportAt: monday,
        workouts: [climbing],
      );
      await openApp(tester, clients: FakeClientRepository([client]));
      final climb = find.textContaining('w\u00A0górę');

      await openTab(tester, 'Postępy');
      await tapText(tester, 'Wytrzymałość');
      await tapText(tester, 'Schody');
      expect(climb, findsOneWidget);
      await tapTooltip(tester, 'Wstecz');

      // Podopieczny może chodzić po innych schodach niż trener.
      await openTab(tester, 'Podopieczni');
      await tapText(tester, 'Anna');
      await tapText(tester, 'Wytrzymałość');
      await tapText(tester, 'Schody');
      expect(find.text('Ostatnio · 14 gru'), findsOneWidget);
      expect(climb, findsNothing);
    });

    onWednesday('trener widzi wytrzymałość podopiecznego', (tester) async {
      settings = settings.withShowsClients(true);
      final client = Client(
        id: 'anna',
        name: 'Anna',
        senderIds: const {'telefon'},
        lastReportAt: monday,
        workouts: workouts(),
      );
      await openApp(tester, clients: FakeClientRepository([client]));
      await tapText(tester, 'Podopieczni');
      await tapText(tester, 'Anna');
      await tapText(tester, 'Wytrzymałość');
      expect(find.text('Protokoły'), findsOneWidget);
      await tapText(tester, 'VO2max');
      expect(find.text('Najlepiej · 21 gru'), findsOneWidget);
    });
  });

  group('ustawienia', () {
    testWidgets('granice stref można przepisać z zegarka', (tester) async {
      settings = settings.withHeartRateZones(HeartRateZones.fromMax(190));
      await openApp(tester);
      await tapTooltip(tester, 'Ustawienia');
      await scrollToText(tester, 'Strefy tętna');
      expect(find.text('114–133 ud./min'), findsOneWidget);
      await tapText(tester, 'Granice z zegarka');
      Finder start(int zone) => find.descendant(
        of: find.byWidgetPredicate(
          (widget) => widget is NumberField && widget.label == 'Z$zone od',
        ),
        matching: find.byType(TextField),
      );
      await tester.enterText(start(2), '95');
      await tapText(tester, 'Zapisz');
      expect(find.textContaining('Granice stref muszą rosnąć'), findsOneWidget);
      await tester.enterText(start(2), '120');
      await tapText(tester, 'Zapisz');
      expect(savedSettings.value.heartRateZones?.rangeOf(2), '120–133');
      expect(
        find.textContaining('Maksymalne 190, Z2 to 120–133'),
        findsOneWidget,
      );

      await tapText(tester, 'Strefy tętna');
      await tapText(tester, 'Usuń strefy');
      expect(savedSettings.value.heartRateZones, isNull);
    });

    testWidgets('moc progową wpisuje się i usuwa', (tester) async {
      await openApp(tester);
      await tapTooltip(tester, 'Ustawienia');
      await scrollToText(tester, 'Moc progowa (FTP)');
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        '235',
      );
      await tapText(tester, 'Zapisz');
      expect(savedSettings.value.thresholdPower, 235);
      await tapText(tester, '235 W');
      await tapText(tester, 'Usuń');
      expect(savedSettings.value.thresholdPower, isNull);
    });

    testWidgets('schody wybiera się z listy', (tester) async {
      await openApp(tester);
      await tapTooltip(tester, 'Ustawienia');
      await scrollToText(tester, 'Schody na siłowni');
      await tapText(tester, StairMachine.technogymClimb.label);
      expect(savedSettings.value.stairMachine, StairMachine.technogymClimb);
      expect(find.text(StairMachine.technogymClimb.label), findsOneWidget);
      await tapText(tester, 'Schody na siłowni');
      await tapText(tester, 'Nie używam schodów');
      expect(savedSettings.value.stairMachine, isNull);
    });
  });

  testWidgets('ekrany wytrzymałości mieszczą się na małym ekranie', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    screen = const Size(320, 568);
    settings = settings
        .withHeartRateZones(HeartRateZones.fromMax(190))
        .withStairMachine(StairMachine.technogymClimb);
    final stairs = endurance(
      '40 min 70% HRmax',
      name: 'Próg mleczanowy',
      equipment: EnduranceEquipment.stairs,
      weeks: {2: '4-6-8-6-4 min, 2 min Z1'},
    );
    final today = clock.now();
    history.saved.addAll([
      enduranceWorkout(stairs, today, output: 8, effort: 6),
      enduranceWorkout(
        endurance('6 × 2 min, 2 min Z1', incline: 18),
        today.subtract(const Duration(days: 7)),
        output: 5.5,
        effort: 9,
      ),
    ]);
    await openApp(tester, plan: _plan([stairs], weeks: 4));

    await openTab(tester, 'Postępy');
    await tapText(tester, 'Wytrzymałość');
    await tapText(tester, 'Przewyższenie');
    await scrollToText(tester, 'VO2max');
    await tapTooltip(tester, 'Wstecz');

    await openTab(tester, 'Narzędzia');
    await scrollToText(tester, 'Minutnik interwałów');
    await tapTooltip(tester, 'Wstecz');

    await openTab(tester, 'Treningi');
    await tapTooltip(tester, 'Edytuj: Mój plan');
    await tapText(tester, 'Blok 1');
    await tapText(tester, 'Bieganie');
    await tapText(tester, 'Część główna (1)');
    await tapText(tester, 'Próg mleczanowy');
    await tapText(tester, 'Wklej protokół z PDF');
    expect(find.text('Wczytaj'), findsOneWidget);
  });

  testWidgets('minutnik interwałów liczy rundy bez zapisu', (tester) async {
    await openApp(tester);
    await tapText(tester, 'Narzędzia');
    await tapText(tester, 'Minutnik interwałów');
    for (var tap = 0; tap < 6; tap++) {
      await tapTooltip(tester, 'Rundy: mniej');
    }
    await tapTooltip(tester, 'Praca: mniej');
    await tapTooltip(tester, 'Przerwa: więcej');
    // 10 s przygotowania, 2 × 25 s pracy i 35 s przerwy.
    expect(find.textContaining('Razem 1 min 35 s'), findsOneWidget);
    await tester.tap(find.text('Start'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Przygotuj się'), findsOneWidget);
    for (var second = 0; second < 10; second++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Interwał 1 z 2'), findsOneWidget);
    await tester.tap(find.text('Zatrzymaj'));
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsOneWidget);

    await tester.tap(find.text('Start'));
    for (var second = 0; second < 96; second++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(find.text('Gotowe'), findsOneWidget);
    expect(find.text('Jeszcze raz'), findsOneWidget);
    expect(history.saved, isEmpty);
  });
}
