import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/backup.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/result_sharing.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/palette.dart';

import '../client_results.dart';
import 'fakes.dart';

void main() {
  late FakeSettingsRepository saved;
  late FakePlanRepository plans;
  late FakeHistoryRepository history;
  late FakeClientRepository clients;
  late FakeFileExchange files;

  setUp(() {
    clients = FakeClientRepository();
    saved = FakeSettingsRepository();
    plans = FakePlanRepository();
    history = FakeHistoryRepository();
    files = FakeFileExchange();
  });

  Future<void> open(
    WidgetTester tester, {
    Size screen = const Size(412, 892),
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlannerApp(
        plans: plans,
        samples: FakePlanRepository([shortPlan]),
        history: history,
        clients: clients,
        settings: await SettingsController.load(saved),
        files: files,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ustawienia'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      80,
      scrollable: find.byType(Scrollable).first,
      // Wygląd jest na końcu, a na małym ekranie lista jest długa.
      maxScrolls: 100,
    );
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  ColorScheme shown(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Scrollable).first)).colorScheme;

  testWidgets('motyw działa od razu i zostaje zapamiętany', (tester) async {
    await open(tester);
    expect(shown(tester).surface, buildColors(AppStyle.light).surface);

    await tap(tester, find.text('Grafitowy'));
    expect(shown(tester).surface, buildColors(AppStyle.graphite).surface);
    expect(saved.value, const AppSettings(style: AppStyle.graphite));
  });

  testWidgets('podpowiedź ciężaru można wyłączyć', (tester) async {
    await open(tester);

    await tap(tester, find.text('Podpowiedź ciężaru'));

    expect(saved.value.suggestsWeights, isFalse);
  });

  testWidgets('korektę w trakcie i sygnały wyłącza się osobno', (tester) async {
    await open(tester);

    await tap(tester, find.text('Korekta w trakcie treningu'));
    expect(saved.value.correctsSets, isFalse);
    expect(saved.value.suggestsWeights, isTrue);

    await tap(tester, find.text('Sygnały po treningu'));
    expect(saved.value.showsSignals, isFalse);
  });

  testWidgets('lżejszy tydzień zaczyna się i kończy ręcznie', (tester) async {
    await open(tester);

    await tap(tester, find.text('Zacznij'));
    expect(saved.value.lighterWeekFrom, isNotNull);
    expect(find.textContaining('Trwa do'), findsOneWidget);

    await tap(tester, find.text('Zakończ'));
    expect(saved.value.lighterWeekFrom, isNull);
  });

  testWidgets('model 1RM i poprawkę RIR wybiera się w ustawieniach', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Poprawka RIR'), findsNothing);

    await tap(tester, find.text('Eksperymentalny'));
    expect(saved.value.estimateMethod, EstimateMethod.experimental);
    expect(find.text('+1'), findsOneWidget);

    await tap(tester, find.byTooltip('Większa poprawka'));
    expect(saved.value.reserveCorrection, 1.5);
    expect(find.text('+1,5'), findsOneWidget);
    await tap(tester, find.byTooltip('Mniejsza poprawka'));
    await tap(tester, find.byTooltip('Mniejsza poprawka'));
    await tap(tester, find.byTooltip('Mniejsza poprawka'));
    expect(saved.value.reserveCorrection, 0);
    expect(find.text('0'), findsOneWidget);

    await tap(tester, find.text('Klasyczny'));
    expect(saved.value.estimateMethod, EstimateMethod.classic);
    expect(find.text('Poprawka RIR'), findsNothing);
  });

  testWidgets('kolory wybiera się osobno', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('Kolor główny: Zielony'));
    await tap(tester, find.byTooltip('Kolor odliczania: Różowy'));
    expect(
      saved.value,
      const AppSettings(actions: AccentColor.green, timer: AccentColor.pink),
    );

    await tap(tester, find.text('Przywróć domyślny wygląd'));
    expect(saved.value, const AppSettings());
    expect(find.text('Przywróć domyślny wygląd'), findsNothing);
  });

  testWidgets('dopasowanie do systemu można wyłączyć i włączyć', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await open(tester);
    expect(shown(tester).surface, Colors.black);

    await tap(tester, find.text('Dopasuj do systemu'));
    expect(saved.value.style, AppStyle.black);
    await tap(tester, find.text('Piaskowy'));
    expect(shown(tester).brightness, Brightness.light);
    await tap(tester, find.text('Dopasuj do systemu'));
    expect(saved.value.followsSystem, isTrue);
    expect(shown(tester).surface, Colors.black);
  });

  testWidgets('ekran może gasnąć, a wygląd zostaje', (tester) async {
    await open(tester);
    await tap(tester, find.text('Ekran nie gaśnie'));
    await tap(tester, find.byTooltip('Kolor główny: Zielony'));
    expect(
      saved.value,
      const AppSettings(actions: AccentColor.green, keepScreenOn: false),
    );

    // Przywrócenie wyglądu nie zmienia ustawienia ekranu.
    await tap(tester, find.text('Przywróć domyślny wygląd'));
    expect(saved.value, const AppSettings(keepScreenOn: false));
  });

  group('kopia zapasowa', () {
    final workout = CompletedWorkout(
      workoutName: 'Krótki trening',
      startedAt: DateTime(2026, 12, 18, 18),
      finishedAt: DateTime(2026, 12, 18, 19),
      logs: [
        ExerciseLog(
          exerciseName: 'Squat',
          results: [SetResult(measure: Measure.reps, value: 6)],
        ),
      ],
    );

    testWidgets('przenosi plany i historię na inne urządzenie', (tester) async {
      plans = FakePlanRepository([shortPlan.copyWith(id: 'moj')]);
      history.saved.add(workout);
      await open(tester);
      await tap(tester, find.text('Zapisz kopię'));
      expect(
        files.savedName,
        matches(RegExp(r'^planer-kopia-\d{4}-\d\d-\d\d\.json$')),
      );
      expect(
        find.text('Zapisano kopię. Plany: 1, treningi w historii: 1.'),
        findsOneWidget,
      );

      // Nowe urządzenie: puste plany i historia.
      final copy = files.saved;
      plans = FakePlanRepository();
      history = FakeHistoryRepository();
      files = FakeFileExchange()..toOpen = copy;
      await tester.pumpWidget(const SizedBox());
      await open(tester);
      await tap(tester, find.text('Wczytaj kopię'));
      expect(find.text('Wczytać kopię?'), findsOneWidget);
      await tester.tap(find.text('Wczytaj'));
      await tester.pumpAndSettle();
      expect(find.text('Wczytano kopię.'), findsOneWidget);
      expect(history.saved.single.workoutName, 'Krótki trening');

      // Lista treningów od razu pokazuje wczytany plan.
      await tester.tap(find.byTooltip('Wstecz'));
      await tester.pumpAndSettle();
      expect(find.text('Plan testowy'), findsWidgets);
      expect(find.byTooltip('Edytuj: Plan testowy'), findsOneWidget);
    });

    testWidgets('przenosi podopiecznych trenera i włącza zakładkę', (
      tester,
    ) async {
      clients = FakeClientRepository([
        Client(
          id: 'anna',
          name: 'Anna',
          senderIds: const {'telefon-anny'},
          lastReportAt: DateTime(2026, 12, 20),
          workouts: [
            workoutFrom(receivedPlan(), 'A', DateTime(2026, 12, 14, 18)),
          ],
        ),
      ]);
      saved.value = AppSettings(
        showsClients: true,
        resultSharing: const ResultSharing.none().withSenderId('moj-telefon'),
      );
      await open(tester);
      await tap(tester, find.text('Zapisz kopię'));
      expect(find.textContaining('podopieczni: 1.'), findsOneWidget);

      final copy = files.saved;
      clients = FakeClientRepository();
      saved = FakeSettingsRepository();
      files = FakeFileExchange()..toOpen = copy;
      await tester.pumpWidget(const SizedBox());
      await open(tester);
      await tap(tester, find.text('Wczytaj kopię'));
      expect(
        find.textContaining('Podopieczni z nowymi wynikami: 1'),
        findsOneWidget,
      );
      await tester.tap(find.text('Wczytaj'));
      await tester.pumpAndSettle();
      expect((await clients.loadAll()).single.name, 'Anna');
      expect(saved.value.showsClients, isTrue);
      expect(saved.value.resultSharing.senderId, 'moj-telefon');
    });

    testWidgets('ta sama kopia drugi raz nic nie dodaje', (tester) async {
      history.saved.add(workout);
      files.toOpen = encodeBackup(
        Backup(plans: [], history: [workout]),
        createdAt: DateTime(2026, 12, 19),
      );
      await open(tester);
      await tap(tester, find.text('Wczytaj kopię'));
      expect(
        find.text('Wszystko z tej kopii już jest w aplikacji.'),
        findsOneWidget,
      );
    });

    testWidgets('zły plik i rezygnacja niczego nie zmieniają', (tester) async {
      await open(tester);
      await tap(tester, find.text('Wczytaj kopię'));
      expect(find.byType(SnackBar), findsNothing);

      files.toOpen = Uint8List.fromList(utf8.encode('{}'));
      await tap(tester, find.text('Wczytaj kopię'));
      expect(
        find.text('Ten plik nie jest kopią zapasową Planera Treningów.'),
        findsOneWidget,
      );
      expect(await plans.loadAll(), isEmpty);
    });
  });

  testWidgets('nieudany zapis pokazuje komunikat', (tester) async {
    saved.failuresLeft = 1;
    await open(tester);
    await tap(tester, find.text('Czarny'));
    expect(shown(tester).surface, Colors.black);
    expect(find.text('Brak miejsca na dysku.'), findsOneWidget);
  });

  testWidgets('mieści się na małym ekranie z dużym tekstem', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, screen: const Size(320, 568));
    await tap(tester, find.byTooltip('Kolor odliczania: Czarno-biały'));
    expect(saved.value.timer, AccentColor.mono);
  });

  test('uszkodzony plik nie blokuje startu', () async {
    saved.isBroken = true;
    final controller = await SettingsController.load(saved);
    expect(controller.current, const AppSettings());
  });
}
