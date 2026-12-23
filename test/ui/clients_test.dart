import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/json_store.dart';
import 'package:planer_treningow/data/plan_share.dart';
import 'package:planer_treningow/data/results_share.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/skipped_workout.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/settings_controller.dart';

import '../client_results.dart';
import 'fakes.dart';

/// Dzień grudnia 2026; 7, 14 i 21 to poniedziałki.
DateTime _day(int day, [int hour = 18]) => DateTime(2026, 12, day, hour);

final _plan = receivedPlan();

ClientReport _report({
  String sender = 'telefon-anny',
  String name = 'Anna Nowak',
  int week = 14,
  double? bodyWeightKg,
}) => ClientReport(
  senderId: sender,
  name: name,
  sentAt: _day(week + 5, 9),
  workouts: [
    workoutFrom(
      _plan,
      'A',
      _day(week),
      comment: 'Bark bolał',
      bodyWeightKg: bodyWeightKg,
    ),
    workoutFrom(_plan, 'C', _day(week + 4), weightKg: 102.5),
  ],
  skipped: [
    SkippedWorkout(
      week: TrainingWeek.of(_day(week)),
      planId: 'plan-trenera',
      workoutName: 'B',
      reason: const SkipReason(SkipCause.noTime),
    ),
  ],
);

String _message(ClientReport report) =>
    resultsMessage(report, describeWeeks: formatWeeks);

void main() {
  late FakePlanRepository plans;
  late FakeClientRepository clients;
  late FakeTextSharing sharing;
  late FakeSettingsRepository settings;

  setUp(() {
    plans = FakePlanRepository();
    clients = FakeClientRepository();
    sharing = FakeTextSharing();
    settings = FakeSettingsRepository();
  });

  void testApp(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(
        name,
        (tester) => withClock(Clock.fixed(_day(21, 12)), () => body(tester)),
      );

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlannerApp(
        plans: plans,
        samples: FakePlanRepository(),
        history: FakeHistoryRepository(),
        clients: clients,
        settings: SettingsController(settings, settings.value),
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

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  /// Wkleja [message] na ekranie otwartym z zakładki Treningi.
  Future<void> paste(WidgetTester tester, String message) async {
    sharing.clipboard = message;
    await tap(tester, find.byTooltip('Wklej kod'));
    await tap(tester, find.text('Wklej ze schowka'));
  }

  /// Aplikacja trenera z podopiecznymi i otwartą zakładką.
  Future<void> openClients(WidgetTester tester, List<Client> saved) async {
    clients = FakeClientRepository(saved);
    settings.value = const AppSettings(showsClients: true);
    await open(tester);
    await tap(tester, find.text('Podopieczni'));
  }

  group('wklejanie wyników', () {
    testApp('pierwsze wyniki dodają osobę i włączają zakładkę', (tester) async {
      await open(tester);
      expect(find.text('Podopieczni'), findsNothing);
      await paste(tester, _message(_report()));

      expect(find.text('Anna Nowak'), findsOneWidget);
      expect(find.text('14–20 gru · 2 z 3 treningów'), findsOneWidget);
      expect(find.text('A: „Bark bolał”'), findsOneWidget);
      expect(find.text('B: nie zrobiony, brak czasu'), findsOneWidget);
      await tap(tester, find.text('Dodaj podopiecznego'));

      // Od razu widać wyniki tej osoby.
      expect(find.text('Tygodnie'), findsOneWidget);
      expect(find.text('Bark bolał'), findsOneWidget);
      expect(find.text('Nie zrobiony · brak czasu'), findsOneWidget);
      await back(tester);
      await tap(tester, find.text('Podopieczni'));
      expect(find.text('Anna Nowak'), findsOneWidget);
      expect(find.textContaining('Ostatnie wyniki: 19 gru'), findsOneWidget);
      expect(settings.value.showsClients, isTrue);
    });

    testApp('następny tydzień trafia do tej samej osoby', (tester) async {
      clients = FakeClientRepository([
        Client.from(_report(week: 7), id: 'anna').renamed('Ania'),
      ]);
      await open(tester);
      await paste(tester, _message(_report()));
      expect(find.text('Ania'), findsOneWidget);
      expect(find.text('Nowe treningi: 2.'), findsOneWidget);
      await tap(tester, find.text('Dodaj wyniki'));
      expect((await clients.loadAll()).single.workouts, hasLength(4));
      expect(find.text('14–20 gru'), findsOneWidget);
    });

    testApp('te same wyniki drugi raz tylko się otwierają', (tester) async {
      clients = FakeClientRepository([Client.from(_report(), id: 'anna')]);
      await open(tester);
      await paste(tester, _message(_report()));
      expect(find.text('Masz już te wyniki.'), findsOneWidget);
      expect(find.text('Dodaj wyniki'), findsNothing);
      await tap(tester, find.text('Zobacz wyniki'));
      expect(find.text('Tygodnie'), findsOneWidget);
    });

    group('z innego telefonu o tej samej nazwie', () {
      setUp(() {
        clients = FakeClientRepository([
          Client.from(_report(week: 7), id: 'anna'),
        ]);
      });

      Future<void> choose(WidgetTester tester, String button) async {
        await open(tester);
        await paste(tester, _message(_report(sender: 'nowy-telefon')));
        expect(find.textContaining('Czy to ta sama osoba?'), findsOneWidget);
        await tap(tester, find.text(button));
      }

      testApp('trener łączy wyniki', (tester) async {
        await choose(tester, 'Dodaj do: Anna Nowak');
        final client = (await clients.loadAll()).single;
        expect(client.workouts, hasLength(4));
        expect(client.senderIds, {'telefon-anny', 'nowy-telefon'});
      });

      testApp('albo dodaje drugą osobę', (tester) async {
        await choose(tester, 'To inna osoba');
        expect(await clients.loadAll(), hasLength(2));
      });
    });

    testApp('błąd zapisu zostaje na ekranie i można ponowić', (tester) async {
      clients.failuresLeft = 1;
      await open(tester);
      await paste(tester, _message(_report()));
      await tap(tester, find.text('Dodaj podopiecznego'));
      expect(find.text('Brak miejsca na dysku.'), findsOneWidget);
      expect(await clients.loadAll(), isEmpty);
      expect(settings.value.showsClients, isFalse);
      await tap(tester, find.text('Wklej ze schowka'));
      await tap(tester, find.text('Dodaj podopiecznego'));
      expect(await clients.loadAll(), hasLength(1));
    });

    testApp('ucięta wiadomość i dwa kody mają własne komunikaty', (
      tester,
    ) async {
      final message = _message(_report());
      await open(tester);
      await paste(tester, message.substring(0, message.length - 30));
      expect(find.textContaining('od podopiecznego jeszcze raz'), findsOne);
      sharing.clipboard =
          '$message\n${planShareMessage(shortPlan, sharedAt: _day(20))}';
      await tap(tester, find.text('Wklej ze schowka'));
      expect(find.textContaining('kilka kodów'), findsOneWidget);
      expect(find.text('Dodaj podopiecznego'), findsNothing);
    });
  });

  group('zakładka Podopieczni', () {
    testApp('włącza się ją w ustawieniach', (tester) async {
      await open(tester);
      await tap(tester, find.byTooltip('Ustawienia'));
      await tester.scrollUntilVisible(find.text('Zakładka Podopieczni'), 200);
      await tap(tester, find.text('Zakładka Podopieczni'));
      await back(tester);
      await tap(tester, find.text('Podopieczni'));
      expect(find.text('Wyniki od podopiecznych'), findsOneWidget);
      await tap(tester, find.text('Wklej wyniki'));
      expect(find.text('Wklej ze schowka'), findsOneWidget);
    });

    testApp('po wyłączeniu wraca do treningów', (tester) async {
      await openClients(tester, []);
      final controller = SettingsScope.of(
        tester.element(find.text('Wyniki od podopiecznych')),
      );
      await controller.change(controller.current.withShowsClients(false));
      await tester.pumpAndSettle();
      expect(find.text('Zacznij od planu'), findsOneWidget);
    });

    testApp('uszkodzony wpis jest widoczny i da się go usunąć', (tester) async {
      clients.damaged.add(
        const DamagedEntry('zly', StorageException('Plik jest uszkodzony.')),
      );
      settings.value = const AppSettings(showsClients: true);
      await open(tester);
      await tap(tester, find.text('Podopieczni'));
      expect(find.textContaining('1 podopieczny'), findsOneWidget);
    });
  });

  group('podopieczny', () {
    testApp('ma tygodnie od najnowszego, z wynikami po rozwinięciu', (
      tester,
    ) async {
      final anna = Client.from(_report(week: 7), id: 'anna').receive(_report());
      await openClients(tester, [anna]);
      await tap(tester, find.text('Anna Nowak'));
      final weeks = [
        for (final text in ['14–20 gru', '7–13 gru'])
          tester.getTopLeft(find.text(text)).dy,
      ];
      expect(weeks.first, lessThan(weeks.last));
      await tap(tester, find.text('C').first);
      expect(find.textContaining('102,5 kg'), findsWidgets);
      // Trener ogląda cudze wyniki, więc niczego w nich nie zmienia.
      expect(find.text('Usuń trening'), findsNothing);
      expect(find.text('Dodaj komentarz'), findsNothing);
    });

    testApp('ma postępy w ćwiczeniach z prognozą na test z planu', (
      tester,
    ) async {
      plans = FakePlanRepository([
        // Ten sam plan u trenera, z datą testu.
        receivedPlan().copyWith(
          id: 'plan-trenera',
          source: () => null,
          fixedTests: [
            TestDay(
              date: DateTime(2027, 1, 4),
              exercises: [
                TestedExercise(name: 'Squat', kind: TestKind.oneRepMax),
              ],
            ),
          ],
        ),
      ]);
      await openClients(tester, [
        Client.from(_report(week: 7), id: 'anna').receive(_report()),
      ]);
      await tap(tester, find.text('Anna Nowak'));
      expect(find.text('Masa ciała'), findsNothing);
      await tap(tester, find.text('Ćwiczenia'));
      await tap(tester, find.text('Squat'));
      expect(find.textContaining('Test 1RM'), findsOneWidget);
      expect(find.textContaining('Prognoza na dzień testu'), findsOneWidget);
    });

    testApp('masa ciała jest tylko u tego, kto ją przysyła', (tester) async {
      await openClients(tester, [
        Client.from(_report(bodyWeightKg: 64.5), id: 'anna'),
      ]);
      await tap(tester, find.text('Anna Nowak'));
      await tap(tester, find.text('Masa ciała'));
      expect(find.textContaining('64,5 kg'), findsWidgets);
    });

    testApp('można zmienić nazwę i go usunąć', (tester) async {
      await openClients(tester, [Client.from(_report(), id: 'anna')]);
      await tap(tester, find.text('Anna Nowak'));
      await tap(tester, find.byTooltip('Więcej'));
      await tap(tester, find.text('Zmień nazwę'));
      await tester.enterText(find.byType(TextField), 'Ania z rana');
      await tap(tester, find.text('Zapisz'));
      expect(find.text('Ania z rana'), findsOneWidget);
      await back(tester);
      expect(find.text('Ania z rana'), findsOneWidget);

      await tap(tester, find.text('Ania z rana'));
      await tap(tester, find.byTooltip('Więcej'));
      await tap(tester, find.text('Usuń'));
      expect(find.textContaining('nic się nie zmieni'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Usuń'));
      expect(await clients.loadAll(), isEmpty);
      expect(find.text('Wyniki od podopiecznych'), findsOneWidget);
    });
  });

  group('sygnały u trenera', () {
    /// Dwa ostatnie treningi z RIR o 1 niższym niż w planie to spadek.
    Client declining() => Client(
      id: 'anna',
      name: 'Anna',
      senderIds: const {'telefon-anny'},
      lastReportAt: _day(19),
      workouts: [
        for (final (index, day) in [30, 37, 44, 48].indexed)
          workoutFrom(
            _plan,
            'A',
            DateTime(2026, 11, day, 18),
            weightKg: index < 2 ? 100 : 85,
          ),
      ],
    );

    testApp('są bez przycisków, które zmieniłyby jego aplikację', (
      tester,
    ) async {
      await openClients(tester, [declining()]);
      await tap(tester, find.text('Anna'));
      expect(find.text('Spadek'), findsOneWidget);
      expect(find.textContaining('Do omówienia z trenerem'), findsNothing);
      expect(find.text('Zacznij lżejszy tydzień'), findsNothing);
    });

    testApp('znikają razem z sygnałami w ustawieniach', (tester) async {
      clients = FakeClientRepository([declining()]);
      settings.value = const AppSettings(
        showsClients: true,
        showsSignals: false,
      );
      await open(tester);
      await tap(tester, find.text('Podopieczni'));
      await tap(tester, find.text('Anna'));
      expect(find.text('Spadek'), findsNothing);
    });
  });
}
