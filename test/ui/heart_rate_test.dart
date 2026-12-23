import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/results_share.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/weekday.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/file_exchange.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/summary_screen.dart';
import 'package:planer_treningow/ui/widgets/heart_rate_chart.dart';

import '../client_results.dart';
import '../endurance.dart';
import '../heart_rate.dart';
import 'fakes.dart';

/// Wtorek, godzina pierwszego interwału.
final _start = DateTime(2026, 12, 15, 18);

const _attach = 'Dołącz tętno z zegarka';

/// Dwa interwały po 4 min z przerwą 3 min, razem 11 min.
final EnduranceExercise _intervals = endurance(
  '2 × 4 min, 3 min',
  warmUp: '',
  coolDown: '',
);

/// Plik z tętnem [beats] przez [minutes] minut od [start].
Uint8List _file({DateTime? start, int beats = 150, int minutes = 20}) =>
    fitFrom(start ?? _start, List.filled(minutes * 60, beats));

void main() {
  late FakeHistoryRepository history;
  late FakeFileExchange files;
  late FakeTextSharing sharing;
  late FakeSettingsRepository settings;
  late DateTime now;
  late FakeClientRepository clients;
  late Size screen;

  setUp(() {
    clients = FakeClientRepository();
    screen = const Size(412, 1100);
    history = FakeHistoryRepository();
    files = FakeFileExchange();
    sharing = FakeTextSharing();
    settings = FakeSettingsRepository()
      ..value = const AppSettings(authorName: 'Anna Nowak');
    now = _start.add(const Duration(hours: 2));
  });

  void testApp(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(
        name,
        (tester) => withClock(Clock(() => now), () => body(tester)),
      );

  void useScreen(WidgetTester tester) {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> open(WidgetTester tester, {FakePlanRepository? plans}) async {
    useScreen(tester);
    await tester.pumpWidget(
      PlannerApp(
        plans: plans ?? FakePlanRepository(),
        samples: FakePlanRepository(),
        history: history,
        clients: clients,
        settings: SettingsController(settings, settings.value),
        files: files,
        sharing: sharing,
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

  Future<void> press(WidgetTester tester, String text) =>
      tap(tester, find.text(text));

  /// Dolny pasek i tytuł albo segmenty mają czasem te same nazwy.
  Future<void> openTab(WidgetTester tester, String name) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(name),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Wybiera plik na otwartym panelu.
  Future<void> choose(WidgetTester tester, Uint8List? file) async {
    files.toOpen = file;
    await press(
      tester,
      find.text('Wybierz plik').evaluate().isEmpty
          ? 'Wybierz inny plik'
          : 'Wybierz plik',
    );
  }

  Future<void> openProgress(WidgetTester tester) async {
    await open(tester);
    await openTab(tester, 'Postępy');
    await press(tester, 'Bieganie');
  }

  group('podsumowanie treningu', () {
    Future<void> finish(WidgetTester tester, CompletedWorkout workout) async {
      useScreen(tester);
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => FilesScope(files: files, child: child!),
          home: SummaryScreen(workout: workout, history: history),
        ),
      );
      await tester.pumpAndSettle();
    }

    testApp('po protokole można od razu dołączyć plik', (tester) async {
      await finish(tester, enduranceWorkout(_intervals, _start));
      expect(find.byType(HeartRateChart), findsNothing);
      await press(tester, _attach);
      await choose(tester, _file(beats: 152));

      expect(find.text('Tętno dołączone'), findsOneWidget);
      expect(find.byType(HeartRateChart), findsOneWidget);
      expect(find.text('152'), findsNWidgets(2));
      expect(find.text('Pełna analiza'), findsNothing);
      final track = history.saved.single.heartRate!;
      expect(track.addedAt, now);
      // Zostaje czas protokołu i 3 minuty po nim, a nie całe 20.
      expect(track.beats, hasLength(14 * 60));
    });

    testApp('po samych ćwiczeniach siłowych nie ma o co pytać', (tester) async {
      await finish(tester, workoutFrom(receivedPlan(), 'A', _start));
      expect(find.text(_attach), findsNothing);
    });
  });

  group('Postępy', () {
    testApp('plik można dołączyć później, zmienić i usunąć', (tester) async {
      await history.add(enduranceWorkout(_intervals, _start));
      await openProgress(tester);
      expect(find.textContaining('z tętnem'), findsNothing);
      await press(tester, _attach);
      await choose(tester, _file(beats: 140));
      expect(find.textContaining('z tętnem'), findsOneWidget);
      expect(find.text('140'), findsNWidgets(2));

      await press(tester, 'Zmień tętno');
      await choose(tester, _file(beats: 160));
      expect(find.text('160'), findsNWidgets(2));
      expect(history.saved.single.heartRate!.beats.first, 160);

      await press(tester, 'Zmień tętno');
      await press(tester, 'Usuń tętno');
      expect(find.byType(HeartRateChart), findsNothing);
      expect(history.saved.single.heartRate, isNull);
      expect(history.saved.single.endurance, hasLength(1));
    });

    testApp('trening siłowy nie ma przycisku', (tester) async {
      await history.add(workoutFrom(receivedPlan(), 'A', _start));
      await open(tester);
      await openTab(tester, 'Postępy');
      await press(tester, 'A');
      expect(find.text('Usuń trening'), findsOneWidget);
      expect(find.text(_attach), findsNothing);
    });

    testApp('zły plik mówi, co jest nie tak, i pozwala wybrać inny', (
      tester,
    ) async {
      await history.add(enduranceWorkout(_intervals, _start));
      await openProgress(tester);
      await press(tester, _attach);
      await choose(tester, Uint8List.fromList('notatki'.codeUnits));
      expect(find.textContaining('To nie jest plik .fit'), findsOneWidget);
      await choose(tester, _file(beats: 0xFF));
      expect(find.textContaining('nie ma pomiaru tętna'), findsOneWidget);
      await choose(tester, _file(start: DateTime(2026, 12, 14, 7, 5)));
      expect(
        find.text(
          'Ten plik jest z innej pory: zaczyna się 14.12.2026, 7:05, '
          'a protokół 15.12.2026, 18:00. Wybierz plik z tego treningu.',
        ),
        findsOneWidget,
      );
      // Rezygnacja z wyboru nic nie zmienia, a dobry plik przechodzi.
      await choose(tester, null);
      expect(find.text('Wybierz plik'), findsOneWidget);
      expect(find.textContaining('z innej pory'), findsNothing);
      expect(history.saved.single.heartRate, isNull);
      await choose(tester, _file());
      expect(history.saved.single.heartRate, isNotNull);
    });

    testApp('nieudany zapis zostawia panel otwarty', (tester) async {
      await history.add(enduranceWorkout(_intervals, _start));
      await openProgress(tester);
      await press(tester, _attach);
      history.failuresLeft = 1;
      await choose(tester, _file());
      expect(find.text('Brak miejsca na dysku.'), findsOneWidget);
      await choose(tester, _file());
      expect(find.byType(HeartRateChart), findsOneWidget);
    });

    testApp('mówi, że zegarek nie zmierzył całego treningu', (tester) async {
      await history.add(
        enduranceWorkout(
          _intervals,
          _start,
        ).withHeartRate(trackOf(_start, [(330, 150)])),
      );
      await openProgress(tester);
      expect(
        find.textContaining('nie zmierzył 50% tego treningu'),
        findsOneWidget,
      );
    });
  });

  group('wysyłanie trenerowi', () {
    final plan = receivedPlan(
      workouts: [
        Workout(
          name: 'Bieganie',
          day: Weekday.tuesday,
          mainExercises: [_intervals],
        ),
      ],
    );
    final workout = enduranceWorkout(
      _intervals,
      _start,
      origin: plan.originOf('Bieganie'),
    );

    Future<void> openPlan(WidgetTester tester) =>
        open(tester, plans: FakePlanRepository([plan]));

    CompletedWorkout sent() =>
        const ResultsCode().decode(sharing.sent!).workouts.single;

    testApp('tętno idzie ze strefami, a można je wyłączyć', (tester) async {
      settings.value = settings.value.withHeartRateZones(
        HeartRateZones.fromMax(190),
      );
      await history.add(workout.withHeartRate(trackOf(_start, [(660, 150)])));
      await openPlan(tester);
      await press(tester, 'Podsumuj i wyślij');
      await press(tester, 'Wyślij…');
      expect(sent().heartRate, isNotNull);
      expect(
        const ResultsCode().decode(sharing.sent!).heartRateZones,
        HeartRateZones.fromMax(190),
      );

      await tester.tap(find.byTooltip('Więcej: Siła'));
      await tester.pumpAndSettle();
      await press(tester, 'Wyślij wyniki trenerowi');
      await press(tester, 'Wyślij też tętno');
      expect(settings.value.resultSharing.includesHeartRate, isFalse);
      await press(tester, 'Wyślij…');
      expect(sent().heartRate, isNull);
      expect(sent().endurance, hasLength(1));
    });

    testApp('bez tętna nie ma o co pytać', (tester) async {
      await history.add(workout);
      await openPlan(tester);
      await press(tester, 'Podsumuj i wyślij');
      expect(find.text('Wyślij też tętno'), findsNothing);
    });

    testApp('plik dołączony po wysłaniu przypomina o wysłaniu', (tester) async {
      await history.add(workout);
      await openPlan(tester);
      await press(tester, 'Podsumuj i wyślij');
      await press(tester, 'Wyślij…');
      expect(sent().heartRate, isNull);
      expect(find.text('Podsumuj i wyślij'), findsNothing);

      now = now.add(const Duration(hours: 1));
      // Znika komunikat o wysłaniu.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await openTab(tester, 'Postępy');
      await press(tester, 'Bieganie');
      await press(tester, _attach);
      expect(
        find.textContaining('Trener zobaczy tętno po wysłaniu'),
        findsOneWidget,
      );
      await choose(tester, _file());
      expect(find.textContaining('Wyślij go jeszcze raz'), findsOneWidget);
      await openTab(tester, 'Treningi');
      await press(tester, 'Podsumuj i wyślij');
      await press(tester, 'Wyślij…');
      expect(sent().heartRate, isNotNull);
      expect(find.text('Podsumuj i wyślij'), findsNothing);
    });

    testApp('plik dołączony na podsumowaniu tygodnia idzie od razu', (
      tester,
    ) async {
      await history.add(workout);
      await openPlan(tester);
      await press(tester, 'Podsumuj i wyślij');
      now = now.add(const Duration(minutes: 5));
      await tester.tap(find.text('Bieganie'));
      await tester.pumpAndSettle();
      await press(tester, _attach);
      await choose(tester, _file());
      expect(find.textContaining('Wyślij go jeszcze raz'), findsNothing);
      now = now.add(const Duration(minutes: 1));
      await press(tester, 'Wyślij…');
      expect(sent().heartRate, isNotNull);
      // Nic już nie czeka, choć plik jest późniejszy niż otwarcie ekranu.
      expect(find.text('Podsumuj i wyślij'), findsNothing);
    });
  });

  group('pełna analiza', () {
    // Lista buduje tylko to, co widać, więc ekran mieści wszystkie karty.
    setUp(() => screen = const Size(412, 3600));

    /// Interwały 0–4 i 7–11 min; tętno zmienia się skokami, żeby liczby dały
    /// się policzyć w pamięci.
    CompletedWorkout measured(
      DateTime start, {
      int shift = 0,
      double? output,
      EnduranceExercise? exercise,
    }) =>
        enduranceWorkout(
          exercise ?? _intervals,
          start,
          output: output,
          effort: 8,
        ).withHeartRate(
          trackOf(start, [
            (120, 140 + shift),
            (120, 160 + shift),
            (180, 120 + shift),
            (120, 150 + shift),
            (120, 182 + shift),
            (180, 130 + shift),
          ]),
        );

    Client client(List<CompletedWorkout> workouts, {HeartRateZones? zones}) =>
        Client(
          id: 'anna',
          name: 'Anna Nowak',
          senderIds: const {'telefon-anny'},
          lastReportAt: now,
          workouts: workouts,
          heartRateZones: zones,
        );

    /// Ekran podopiecznego z rozwiniętym ostatnim treningiem.
    Future<void> openClient(WidgetTester tester, Client client) async {
      clients = FakeClientRepository([client]);
      settings.value = settings.value.withShowsClients(true);
      await open(tester);
      await openTab(tester, 'Podopieczni');
      await press(tester, 'Anna Nowak');
      await tap(tester, find.text('Bieganie').first);
    }

    /// Wartość wskaźnika [label] z karty wskaźników.
    String metric(WidgetTester tester, String label) {
      final row = find.ancestor(
        of: find.text(label),
        matching: find.byType(Row),
      );
      return tester
          .widgetList<Text>(
            find.descendant(of: row.first, matching: find.byType(Text)),
          )
          .last
          .data!;
    }

    HeartRateChart chart(WidgetTester tester) =>
        tester.widget<HeartRateChart>(find.byType(HeartRateChart).first);

    testApp('trener widzi wskaźniki, interwały i strefy', (tester) async {
      await openClient(
        tester,
        client([
          measured(_start, output: 12),
        ], zones: HeartRateZones.fromMax(200)),
      );
      await press(tester, 'Pełna analiza');
      expect(find.text('Cały protokół · 0:00–11:00'), findsOneWidget);
      expect(metric(tester, 'Średnio w interwałach'), '158');
      expect(metric(tester, 'Powyżej 90% maksymalnego'), '2:00');
      // Po pierwszym 40, po drugim 52.
      expect(metric(tester, 'Spadek po ${noBreak('60 s')}'), '−46');
      // 200 m na minutę przy średnio 158 uderzeniach.
      expect(metric(tester, 'Na jedno uderzenie serca'), '1,27 m');
      // Z2 przez 3 min, Z3 przez 4, Z4 i Z5 po 2.
      expect(metric(tester, 'TRIMP'), '36');
      expect(metric(tester, 'RPE × minuty'), '88');
      expect(find.text('Dryf tętna'), findsNothing);

      expect(find.text('Interwały'), findsOneWidget);
      expect(find.text('182'), findsWidgets);
      await press(tester, 'Przerwy');
      for (final cell in ['−40', '−52']) {
        expect(find.text(cell), findsWidgets);
      }
      expect(find.text('Tętno maksymalne: 200'), findsOneWidget);
      expect(find.text('4:00 · 36%'), findsOneWidget);
      expect(find.text('Porównanie'), findsNothing);
      expect(find.textContaining('tętno doszło do'), findsNothing);
    });

    testApp('podopieczny ma sam skrót', (tester) async {
      await history.add(measured(_start));
      await openProgress(tester);
      expect(find.byType(HeartRateChart), findsOneWidget);
      expect(find.text('Pełna analiza'), findsNothing);
      await press(tester, 'Wytrzymałość');
      expect(find.text('Obciążenie'), findsNothing);
      await press(tester, 'VO2max');
      await press(tester, 'tętno średnie 148, maksymalne 182');
      expect(find.text('Interwały'), findsNothing);
    });

    testApp('trener analizuje tak samo własne treningi', (tester) async {
      settings.value = settings.value.withShowsClients(true);
      await history.add(measured(_start.subtract(const Duration(days: 7))));
      await history.add(measured(_start));
      await open(tester);
      await openTab(tester, 'Postępy');
      await tap(tester, find.text('Bieganie').first);
      await press(tester, 'Pełna analiza');
      expect(find.text('Interwały'), findsOneWidget);
      expect(find.text('Powyżej 90%'), findsNothing);
      // Własne strefy trafiają do ustawień.
      await press(tester, 'Podaj tętno maksymalne');
      await tester.enterText(find.byType(TextField), '200');
      await press(tester, 'Zapisz');
      expect(settings.value.heartRateZones, HeartRateZones.fromMax(200));
      expect(find.text('Tętno maksymalne: 200'), findsOneWidget);
      // Przelicza się też trening do porównania.
      expect(find.text('Powyżej 90%'), findsOneWidget);
    });

    testApp('wiersz tabeli zaznacza interwał, a fragment da się przybliżyć', (
      tester,
    ) async {
      await openClient(tester, client([measured(_start)]));
      await press(tester, 'Pełna analiza');
      // Numer jest też w legendzie wykresu pod tabelą.
      await tap(tester, find.text('1').first);
      expect(find.text('Interwał 1 · 0:00–7:00'), findsOneWidget);
      expect(find.text('Wysiłek do 4:00, potem przerwa.'), findsOneWidget);
      await press(tester, 'Cały wykres');
      expect(chart(tester).selection, isNull);

      final box = tester.getRect(find.byType(HeartRateChart).first);
      await tester.dragFrom(
        Offset(box.left + 60, box.center.dy),
        const Offset(120, 0),
      );
      await tester.pumpAndSettle();
      final selection = chart(tester).selection!;
      expect(selection.from, greaterThan(Duration.zero));
      expect(selection.to, greaterThan(selection.from));
      expect(find.textContaining('Zaznaczenie · '), findsOneWidget);
      expect(find.textContaining('na minutę'), findsOneWidget);

      await press(tester, 'Przybliż');
      expect(chart(tester).window, selection);
      expect(chart(tester).selection, isNull);
      await press(tester, 'Cały wykres');
      expect(chart(tester).window.from, Duration.zero);
      expect(find.text('Cały protokół · 0:00–11:00'), findsOneWidget);

      // Drgnięcie palca niczego nie zaznacza, a dotknięcie znosi zaznaczenie.
      await tester.dragFrom(box.center, const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(chart(tester).selection, isNotNull);
      await tester.tapAt(box.center);
      await tester.pumpAndSettle();
      expect(chart(tester).selection, isNull);
    });

    testApp('strefy podopiecznego wpisuje trener, gdy ich nie przysłał', (
      tester,
    ) async {
      await openClient(tester, client([measured(_start)]));
      await press(tester, 'Pełna analiza');
      expect(find.text('TRIMP'), findsNothing);
      await press(tester, 'Podaj tętno maksymalne');
      expect(find.text('Anna Nowak'), findsOneWidget);
      await press(tester, 'Zapisz');
      expect(
        find.text('Tętno maksymalne: podaj od 100 do 230.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), '180');
      await press(tester, 'Zapisz');
      expect(find.text('TRIMP'), findsOneWidget);
      // Tętno było wyższe, niż podano.
      expect(find.textContaining('tętno doszło do 182'), findsOneWidget);
      final saved = (await clients.loadAll()).single;
      expect(saved.heartRateZones, HeartRateZones.fromMax(180));
      expect(settings.value.heartRateZones, isNull);
    });

    testApp('strefy są też w menu podopiecznego', (tester) async {
      await openClient(
        tester,
        client([measured(_start)], zones: HeartRateZones.fromMax(180)),
      );
      await tap(tester, find.byTooltip('Więcej'));
      await press(tester, 'Strefy tętna');
      expect(find.text('90–108 ud./min'), findsOneWidget);
      await press(tester, 'Usuń strefy');
      expect((await clients.loadAll()).single.heartRateZones, isNull);
    });

    testApp('porównuje z treningiem, który wybierze trener', (tester) async {
      DateTime weeksAgo(int weeks) =>
          DateTime(_start.year, _start.month, _start.day - 7 * weeks, 18);
      final longer = endurance('3 × 4 min, 3 min', warmUp: '', coolDown: '');
      await openClient(
        tester,
        client([
          measured(_start, output: 12),
          measured(weeksAgo(1), shift: 5, exercise: longer, output: 11.5),
          measured(weeksAgo(2), shift: 10, output: 11),
        ]),
      );
      await press(tester, 'Pełna analiza');
      // Domyślnie ostatni z takimi samymi odcinkami.
      expect(find.text('Porównanie'), findsOneWidget);
      expect(find.text('192'), findsOneWidget);
      expect(find.text('Protokół'), findsNothing);
      await press(tester, 'Z treningiem: 1 gru · 2 × 4 min');
      await press(tester, '8 gru · 3 × 4 min');
      expect(find.text('187'), findsOneWidget);
      expect(find.text('Protokół'), findsOneWidget);
      expect(find.text('11,5'), findsOneWidget);
      expect(find.text('Nachylenie (%)'), findsNothing);

      expect(chart(tester).lines, hasLength(1));
      await press(tester, 'Nałóż inny trening');
      expect(chart(tester).lines, hasLength(2));
    });

    testApp('mówi o różnicach, których nie widać w skrócie', (tester) async {
      await openClient(
        tester,
        client([
          measured(_start, exercise: endurance('2 × 4 min, 3 min', incline: 5)),
          measured(
            _start.subtract(const Duration(days: 7)),
            exercise: endurance('2 × 4 min, 2 min', incline: 4),
          ),
        ]),
      );
      await press(tester, 'Pełna analiza');
      expect(find.text('Protokół'), findsNothing);
      expect(find.textContaining('różnią się przerwy'), findsOneWidget);
      expect(find.text('Nachylenie (%)'), findsOneWidget);
    });

    testApp('wiele interwałów rozwija się na życzenie', (tester) async {
      final exercise = endurance('20 × 30 s, 30 s', warmUp: '', coolDown: '');
      await openClient(
        tester,
        client([
          enduranceWorkout(exercise, _start).withHeartRate(
            trackOf(_start, [
              for (var index = 0; index < 20; index++) ...[
                (30, 150 + index),
                (30, 130),
              ],
            ]),
          ),
        ]),
      );
      await press(tester, 'Pełna analiza');
      // Pod nałożonymi liniami i w porównaniu pierwszego z ostatnim.
      expect(find.text('20'), findsNWidgets(2));
      await press(tester, 'Pokaż wszystkie (20)');
      expect(find.text('20'), findsNWidgets(3));
      // Na wykresie jest kilka linii, zawsze z pierwszą i ostatnią.
      final overlay = tester
          .widgetList<HeartRateChart>(find.byType(HeartRateChart))
          .last;
      expect(overlay.lines, hasLength(6));
      expect(overlay.lines.first.beats.first, 150);
      expect(overlay.lines.last.beats.first, 169);
    });

    testApp('daleki wiersz tabeli wraca do wykresu na górze', (tester) async {
      screen = const Size(412, 760);
      final exercise = endurance('12 × 1 min, 1 min', warmUp: '', coolDown: '');
      settings.value = settings.value.withShowsClients(true);
      await history.add(
        enduranceWorkout(
          exercise,
          _start,
        ).withHeartRate(trackOf(_start, [(1380, 150)])),
      );
      await openProgress(tester);
      await press(tester, 'Pełna analiza');
      // Wykres jest wtedy tak daleko, że lista go nie buduje.
      await tester.scrollUntilVisible(
        find.textContaining('Dotknij wiersza'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Cały protokół'), findsNothing);
      await tap(tester, find.text('12').first);
      expect(find.text('Interwał 12 · 22:00–23:00'), findsOneWidget);
    });

    testApp('historia protokołu prowadzi do analizy i ma obciążenie', (
      tester,
    ) async {
      await openClient(
        tester,
        client([measured(_start)], zones: HeartRateZones.fromMax(200)),
      );
      await press(tester, 'Wytrzymałość');
      expect(find.textContaining(noBreak('RPE × minuty: 88')), findsOneWidget);
      expect(find.textContaining(noBreak('TRIMP: 36')), findsOneWidget);
      await press(tester, 'Obciążenie');
      expect(find.text('88'), findsOneWidget);
      await press(tester, 'VO2max');
      await press(tester, 'tętno średnie 148, maksymalne 182');
      expect(find.text('Interwały'), findsOneWidget);
    });

    for (final language in [Language.polish, Language.english]) {
      testApp('mieści się na małym ekranie (${language.code})', (tester) async {
        screen = const Size(320, 640);
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        settings.value = const AppSettings(showsClients: true)
            .withLanguage(language);
        await history.add(
          measured(_start.subtract(const Duration(days: 7)), output: 11),
        );
        // Różne długości zajmują w tabeli najwięcej miejsca.
        await history.add(
          measured(
            _start,
            output: 12,
            exercise: endurance('2-3-2 min, 2 min', warmUp: '', coolDown: ''),
          ),
        );
        settings.value = settings.value.withHeartRateZones(
          HeartRateZones.fromMax(200),
        );
        await open(tester);
        await openTab(tester, tr('Postępy', 'Progress'));
        await tap(tester, find.text('Bieganie').first);
        await press(tester, tr('Pełna analiza', 'Full analysis'));
        // Każda karta musi się narysować bez przepełnienia.
        await tester.scrollUntilVisible(
          find.text(tr('Jak to liczymy', 'How we work it out')),
          150,
          scrollable: find.byType(Scrollable).last,
          maxScrolls: 100,
        );
        await press(tester, tr('Jak to liczymy', 'How we work it out'));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
