import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/plan_share.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/settings_controller.dart';

import 'fakes.dart';

final _lastWeek = DateTime(2026, 12, 13, 10);

/// Plan od trenera, który klient dodał tydzień temu.
TrainingPlan _installed({DateTime? sharedAt}) => TrainingPlan(
  id: 'plan-klienta',
  name: 'Plan testowy',
  workouts: [shortWorkout],
  source: PlanSource(
    originId: shortPlan.id,
    sharedAt: sharedAt ?? _lastWeek,
    author: 'Jan Kubasiak',
  ),
);

void main() {
  late FakePlanRepository plans;
  late FakeTextSharing sharing;
  late FakeSettingsRepository settings;

  setUp(() {
    sharing = FakeTextSharing();
    settings = FakeSettingsRepository();
  });

  Future<void> openApp(
    WidgetTester tester, {
    List<TrainingPlan> own = const [],
  }) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    plans = FakePlanRepository(own);
    await tester.pumpWidget(
      PlannerApp(
        plans: plans,
        samples: FakePlanRepository(),
        history: FakeHistoryRepository(),
        settings: SettingsController(settings, settings.value),
        sharing: sharing,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester, String plan) =>
      tap(tester, find.byTooltip('Więcej: $plan'));

  String message({DateTime? sharedAt}) => planShareMessage(
    shortPlan,
    sharedAt: sharedAt ?? DateTime(2026, 12, 20, 16),
    author: 'Jan Kubasiak',
  );

  group('udostępnianie', () {
    testWidgets('za pierwszym razem pyta o podpis i kopiuje wiadomość', (
      tester,
    ) async {
      await openApp(tester, own: [shortPlan]);
      await openMenu(tester, 'Plan testowy');
      await tap(tester, find.text('Udostępnij'));

      expect(find.widgetWithText(AlertDialog, 'Podpis'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Jan Kubasiak');
      await tap(tester, find.text('Zapisz'));
      expect(settings.value.authorName, 'Jan Kubasiak');
      expect(find.text('1 trening · 3 ćwiczenia'), findsOneWidget);

      await tap(tester, find.text('Kopiuj wiadomość'));
      expect(find.textContaining('Skopiowano wiadomość'), findsOneWidget);
      final copied = sharing.clipboard!;
      expect(copied, startsWith('Plan treningowy „Plan testowy” od Jan'));
      expect(
        decodePlanCode(copied).plan.workouts.single.name,
        'Krótki trening',
      );

      await tap(tester, find.text('Wyślij…'));
      expect(sharing.sent, copied);
      expect(sharing.sentSubject, 'Plan treningowy: Plan testowy');
    });

    testWidgets('z zapisanym podpisem nie pyta, a na komputerze nie wysyła', (
      tester,
    ) async {
      settings.value = const AppSettings(authorName: 'Jan Kubasiak');
      sharing.canSend = false;
      await openApp(tester, own: [shortPlan]);
      await openMenu(tester, 'Plan testowy');
      await tap(tester, find.text('Udostępnij'));

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Jan Kubasiak'), findsOneWidget);
      expect(find.text('Wyślij…'), findsNothing);
    });

    testWidgets('bez dostępu do schowka mówi, że nie skopiował', (
      tester,
    ) async {
      settings.value = const AppSettings().withAuthorName('Jan');
      sharing.isDenied = true;
      await openApp(tester, own: [shortPlan]);
      await tap(tester, find.byTooltip('Więcej: Plan testowy'));
      await tap(tester, find.text('Udostępnij'));
      await tap(tester, find.text('Kopiuj wiadomość'));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Nie udało się skopiować'), findsOneWidget);
    });

    testWidgets('pustego planu nie da się udostępnić', (tester) async {
      await openApp(
        tester,
        own: [TrainingPlan(id: 'pusty', name: 'Pusty plan')],
      );
      await openMenu(tester, 'Pusty plan');
      await tap(tester, find.text('Udostępnij'));
      expect(find.textContaining('nie ma jeszcze treningów'), findsOneWidget);
    });
  });

  group('plan z kodu', () {
    testWidgets('klient wkleja wiadomość i dostaje plan od trenera', (
      tester,
    ) async {
      sharing.clipboard = message();
      await openApp(tester);
      await tap(tester, find.text('Mam kod od trenera'));
      await tap(tester, find.text('Wklej ze schowka'));

      expect(
        find.textContaining('od Jan Kubasiak · udostępniony'),
        findsOneWidget,
      );
      expect(find.text('Krótki trening · 3 ćwiczenia'), findsOneWidget);
      await tap(tester, find.text('Dodaj plan'));

      expect(
        find.text('Plan „Plan testowy” jest w Twoich planach.'),
        findsOneWidget,
      );
      final added = (await plans.loadAll()).single;
      expect(added.source?.author, 'Jan Kubasiak');
      expect(added.id, isNot(shortPlan.id));
      // Planu od trenera się nie edytuje ani nie udostępnia dalej.
      expect(find.byTooltip('Edytuj: Plan testowy'), findsNothing);
      expect(find.textContaining('od Jan Kubasiak · wersja z'), findsOneWidget);
      await openMenu(tester, 'Plan testowy');
      expect(find.text('Udostępnij'), findsNothing);
      expect(find.text('Zrób własną kopię'), findsOneWidget);
    });

    testWidgets('nowsza wersja zastępuje plan zamiast dodawać drugi', (
      tester,
    ) async {
      await openApp(tester, own: [_installed()]);
      await tap(tester, find.byTooltip('Dodaj plan z kodu'));
      await tester.enterText(find.byType(TextField), message());
      await tester.pumpAndSettle();

      expect(find.textContaining('Nowa wersja go zastąpi'), findsOneWidget);
      await tap(tester, find.text('Zaktualizuj plan'));
      final all = await plans.loadAll();
      expect(all, hasLength(1));
      expect(all.single.id, 'plan-klienta');
      expect(all.single.source?.sharedAt, DateTime(2026, 12, 20, 16));
    });

    testWidgets('tej samej wersji nie dodaje drugi raz', (tester) async {
      await openApp(
        tester,
        own: [_installed(sharedAt: DateTime(2026, 12, 20, 16))],
      );
      await tap(tester, find.byTooltip('Dodaj plan z kodu'));
      await tester.enterText(find.byType(TextField), message());
      await tester.pumpAndSettle();

      final button = find.widgetWithText(FilledButton, 'Masz już ten plan');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
    });

    testWidgets('zły tekst i pusty schowek mają objaśnienia', (tester) async {
      await openApp(tester);
      await tap(tester, find.byTooltip('Dodaj plan z kodu'));
      await tap(tester, find.text('Wklej ze schowka'));
      expect(find.textContaining('Schowek jest pusty'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Cześć, jutro o 18?');
      await tester.pumpAndSettle();
      expect(find.textContaining('nie ma kodu planu'), findsOneWidget);
      expect(find.text('Dodaj plan'), findsNothing);
    });

    testWidgets('bez dostępu do schowka mówi, jak wkleić ręcznie', (
      tester,
    ) async {
      sharing.isDenied = true;
      await openApp(tester);
      await tap(tester, find.byTooltip('Dodaj plan z kodu'));
      await tap(tester, find.text('Wklej ze schowka'));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Nie ma dostępu do schowka'), findsOneWidget);
    });

    testWidgets('własna kopia planu od trenera da się edytować', (
      tester,
    ) async {
      await openApp(tester, own: [_installed()]);
      await openMenu(tester, 'Plan testowy');
      await tap(tester, find.text('Zrób własną kopię'));

      expect(
        find.byTooltip('Edytuj: Plan testowy (moja kopia)'),
        findsOneWidget,
      );
      final copy = (await plans.loadAll()).firstWhere(
        (plan) => plan.name == 'Plan testowy (moja kopia)',
      );
      expect(copy.isFromTrainer, isFalse);
    });
  });

  testWidgets('podpis można zmienić w ustawieniach', (tester) async {
    await openApp(tester);
    await tap(tester, find.byTooltip('Ustawienia'));
    // Sekcja jest pod asystentem, poza pierwszym ekranem listy, więc
    // przewija się aż do następnej.
    await tester.scrollUntilVisible(
      find.text('Kopia zapasowa'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(tester, find.text('Podpis w planach'));
    await tester.enterText(find.byType(TextField), 'Trener Janek');
    await tap(tester, find.text('Zapisz'));
    expect(settings.value.authorName, 'Trener Janek');
    expect(find.text('Trener Janek'), findsOneWidget);
  });
}
