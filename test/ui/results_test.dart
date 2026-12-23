import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/results_share.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/result_sharing.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/skipped_workout.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/settings_controller.dart';

import '../client_results.dart';
import 'fakes.dart';

/// Dzień grudnia 2026; 7, 14 i 21 to poniedziałki.
DateTime _day(int day, [int hour = 18, int minute = 0]) =>
    DateTime(2026, 12, day, hour, minute);

const _button = 'Podsumuj i wyślij';

void main() {
  final plan = receivedPlan();
  late FakePlanRepository plans;
  late FakeHistoryRepository history;
  late FakeTextSharing sharing;
  late FakeSettingsRepository settings;
  late DateTime now;

  setUp(() {
    plans = FakePlanRepository([plan]);
    history = FakeHistoryRepository();
    sharing = FakeTextSharing();
    settings = FakeSettingsRepository()
      ..value = const AppSettings(authorName: 'Anna Nowak');
    now = _day(18, 19, 5);
  });

  void train(String name, int day, {double? bodyWeightKg}) => history.saved.add(
    workoutFrom(plan, name, _day(day), bodyWeightKg: bodyWeightKg),
  );

  /// Test z podstawionym zegarem.
  void testApp(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(
        name,
        (tester) => withClock(Clock(() => now), () => body(tester)),
      );

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlannerApp(
        plans: plans,
        samples: FakePlanRepository(),
        history: history,
        clients: FakeClientRepository(),
        settings: SettingsController(settings, settings.value),
        sharing: sharing,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Więcej: Siła'));
    await tester.pumpAndSettle();
    await press(tester, 'Wyślij wyniki trenerowi');
  }

  ClientReport sent() => const ResultsCode().decode(sharing.sent!);
  ResultSharing state() => settings.value.resultSharing;

  group('po treningu', () {
    /// Piątkowy trening przerwany po jednej serii, do zapisania na starcie.
    Future<void> leaveUnfinished() async {
      final session = WorkoutSession(
        workout: Workout(name: 'C', mainExercises: [squat]),
        startedAt: _day(18),
        assigned: plan.assign('C'),
      )..logSet(0, SetResult(measure: Measure.reps, value: 5, weightKg: 90));
      await history.saveUnfinished((
        session: session,
        stepIndex: 0,
        savedAt: _day(18, 19),
      ));
    }

    testApp('komentarz trafia do podsumowania tygodnia i do trenera', (
      tester,
    ) async {
      train('A', 14);
      await leaveUnfinished();
      await open(tester);
      await press(tester, 'Zakończ i zapisz');
      expect(find.text('Trening ukończony'), findsOneWidget);

      await press(tester, 'Dodaj komentarz');
      await tester.enterText(find.byType(TextField), 'Lekko poszło');
      await press(tester, 'Zapisz');
      expect(find.text('Lekko poszło'), findsOneWidget);
      expect(history.saved.last.comment, 'Lekko poszło');
      expect(history.saved, hasLength(2));

      expect(
        find.textContaining('14–20 gru · 2 z 3 treningów'),
        findsOneWidget,
      );
      await press(tester, _button);
      expect(find.text('Podsumowanie tygodnia'), findsOneWidget);
      expect(find.text('Lekko poszło'), findsOneWidget);
      await press(tester, 'Wyślij…');

      final report = sent();
      expect(report.name, 'Anna Nowak');
      expect(report.workouts.map((workout) => workout.comment), [
        '',
        'Lekko poszło',
      ]);
      expect(report.skipped.single.workoutName, 'B');
      // Wraca na podsumowanie treningu, już bez przypomnienia.
      expect(find.text('Trening ukończony'), findsOneWidget);
      expect(find.text(_button), findsNothing);
      await press(tester, 'Wróć do treningów');
      expect(find.text(_button), findsNothing);
    });

    testApp('w środku tygodnia nie ma przypomnienia', (tester) async {
      now = _day(16, 19, 5);
      train('A', 14);
      final session = WorkoutSession(
        workout: Workout(name: 'B', mainExercises: [squat]),
        startedAt: _day(16),
        assigned: plan.assign('B'),
      )..logSet(0, SetResult(measure: Measure.reps, value: 5, weightKg: 90));
      await history.saveUnfinished((
        session: session,
        stepIndex: 0,
        savedAt: _day(16, 19),
      ));
      await open(tester);
      await press(tester, 'Zakończ i zapisz');
      expect(find.text('Dodaj komentarz'), findsOneWidget);
      expect(find.text(_button), findsNothing);
    });

    testApp('komentarz z błędem zapisu nie znika bez słowa', (tester) async {
      await leaveUnfinished();
      await open(tester);
      await press(tester, 'Zakończ i zapisz');
      await press(tester, 'Dodaj komentarz');
      await tester.enterText(find.byType(TextField), 'Ciężko');
      history.failuresLeft = 1;
      await press(tester, 'Zapisz');
      expect(find.text('Brak miejsca na dysku.'), findsOneWidget);
      expect(find.text('Dodaj komentarz'), findsOneWidget);
    });
  });

  group('zakładka Treningi', () {
    testApp('przypomina, gdy minie dzień ostatniego treningu', (tester) async {
      train('A', 14);
      train('B', 16);
      now = _day(18, 21);
      await open(tester);
      expect(find.text(_button), findsNothing);

      // Aplikacja zostaje otwarta przez noc.
      now = _day(19, 8);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text(_button), findsOneWidget);
      expect(find.textContaining('2 z 3 treningów'), findsOneWidget);
      expect(find.textContaining('Trener: Jan Kubasiak'), findsOneWidget);
    });

    testApp('bez planu od trenera nic nie wysyła', (tester) async {
      plans = FakePlanRepository([plan.ownCopy(id: 'moj', name: 'Mój')]);
      now = _day(28);
      await open(tester);
      expect(find.text(_button), findsNothing);
      await tester.tap(find.byTooltip('Więcej: Mój'));
      await tester.pumpAndSettle();
      expect(find.text('Wyślij wyniki trenerowi'), findsNothing);
    });

    testApp('przypomnienie da się wyłączyć', (tester) async {
      train('A', 14);
      now = _day(20);
      await open(tester);
      await press(tester, _button);
      await tap(tester, find.text('Przypominaj co tydzień'));
      expect(state().reminds, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(_button), findsNothing);
    });
  });

  group('powody', () {
    Finder pill(String label) => find.text(label);

    testApp('wybiera się jednym dotknięciem i można je zmienić', (
      tester,
    ) async {
      train('A', 14);
      train('C', 18);
      await open(tester);
      await press(tester, _button);
      await tap(tester, pill('Choroba'));
      expect(state().reasons.single.reason!.cause, SkipCause.illness);
      await tap(tester, pill('Zmęczenie'));
      expect(state().reasons.single.reason!.cause, SkipCause.fatigue);
      await tap(tester, pill('Zmęczenie'));
      expect(state().reasons, isEmpty);

      await tap(tester, pill('Inny…'));
      await tester.enterText(find.byType(TextField), 'Wyjazd służbowy');
      await press(tester, 'Zapisz');
      expect(find.text('Wyjazd służbowy'), findsOneWidget);

      // Wybór zostaje, gdy podopieczny wyśle wyniki dopiero później.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await press(tester, _button);
      await press(tester, 'Wyślij…');
      expect(sent().skipped.single.reason!.label, 'Wyjazd służbowy');
    });

    testApp('za cały tydzień bez treningu podaje się jeden', (tester) async {
      settings.value = settings.value.withResultSharing(
        const ResultSharing.none().withSenderId('abc').withSent(const [
          'plan-trenera',
        ], _markOf(11)),
      );
      for (final (name, day) in [('A', 7), ('B', 9), ('C', 11)]) {
        train(name, day);
      }
      now = _day(21, 8);
      await open(tester);
      expect(find.textContaining('14–20 gru · bez treningów'), findsOneWidget);
      await press(tester, _button);
      expect(find.text('Tydzień bez treningu'), findsOneWidget);
      await tap(tester, pill('Choroba'));
      await press(tester, 'Wyślij…');
      expect(sent().workouts, isEmpty);
      expect(sent().skipped.map((skipped) => skipped.workoutName), [
        'A',
        'B',
        'C',
      ]);
      expect(
        sent().skipped.every(
          (skipped) => skipped.reason!.cause == SkipCause.illness,
        ),
        isTrue,
      );
    });
  });

  group('wysyłanie', () {
    setUp(() {
      train('A', 14, bodyWeightKg: 81.5);
      train('B', 16);
      train('C', 18);
    });

    testApp('za pierwszym razem pyta o podpis', (tester) async {
      settings.value = const AppSettings();
      await open(tester);
      await press(tester, _button);
      await press(tester, 'Wyślij…');
      expect(find.byType(AlertDialog), findsOneWidget);
      await press(tester, 'Zapisz');
      // Bez podpisu trener nie wiedziałby, czyje to wyniki.
      expect(find.byType(AlertDialog), findsOneWidget);
      await press(tester, 'Anuluj');
      expect(sharing.sent, isNull);
      expect(state().sent, isEmpty);

      await press(tester, 'Wyślij…');
      await tester.enterText(find.byType(TextField), 'Anna');
      await tester.pump();
      await press(tester, 'Zapisz');
      expect(sent().name, 'Anna');
      expect(settings.value.authorName, 'Anna');
      expect(sharing.sentSubject, 'Wyniki treningów');
      expect(sharing.sent, startsWith('Wyniki treningów: Anna, 14–20 gru.'));
    });

    testApp('następne wyniki mają ten sam identyfikator', (tester) async {
      await open(tester);
      await press(tester, _button);
      await press(tester, 'Wyślij…');
      final sender = sent().senderId;
      expect(sender, state().senderId);
      expect(sender, hasLength(16));

      train('A', 21);
      now = _day(28, 8);
      await tester.pumpWidget(const SizedBox());
      await open(tester);
      await press(tester, _button);
      await press(tester, 'Wyślij…');
      expect(sent().senderId, sender);
      expect(sent().workouts, hasLength(1));
    });

    testApp('masa ciała idzie dopiero za zgodą', (tester) async {
      await open(tester);
      await press(tester, _button);
      await press(tester, 'Kopiuj wiadomość');
      ClientReport copied() => const ResultsCode().decode(sharing.clipboard!);
      expect(copied().workouts.first.bodyWeightKg, isNull);
      await tap(tester, find.text('Wyślij też masę ciała'));
      await press(tester, 'Kopiuj wiadomość');
      expect(copied().workouts.first.bodyWeightKg, 81.5);
    });

    testApp('zamknięte okno udostępniania nic nie oznacza jako wysłane', (
      tester,
    ) async {
      sharing.isDismissed = true;
      await open(tester);
      await press(tester, _button);
      await press(tester, 'Wyślij…');
      expect(state().sent, isEmpty);
      expect(find.text('Podsumowanie tygodnia'), findsOneWidget);
      expect(find.textContaining('Wysłane 18.12'), findsNothing);
    });

    testApp('skopiowana wiadomość liczy się jako wysłana', (tester) async {
      sharing.canSend = false;
      await open(tester);
      await press(tester, _button);
      expect(find.text('Wyślij…'), findsNothing);
      await press(tester, 'Kopiuj wiadomość');
      expect(find.text('Wysłane 18.12.2026, 19:05'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(_button), findsNothing);
    });

    testApp('odmowa schowka nie oznacza jako wysłane', (tester) async {
      sharing.isDenied = true;
      await open(tester);
      await press(tester, _button);
      await press(tester, 'Kopiuj wiadomość');
      expect(find.textContaining('Nie udało się skopiować'), findsOneWidget);
      expect(state().sent, isEmpty);
    });

    testApp('z menu planu można wysłać jeszcze raz', (tester) async {
      await open(tester);
      await press(tester, _button);
      await press(tester, 'Wyślij…');
      sharing.sent = null;
      await openMenu(tester);
      expect(find.text('Wysłane 18.12.2026, 19:05'), findsOneWidget);
      await press(tester, 'Wyślij…');
      expect(sent().workouts, hasLength(3));
    });

    testApp('z menu idzie też tydzień w trakcie', (tester) async {
      train('A', 21);
      now = _day(22, 9);
      await open(tester);
      await openMenu(tester);
      expect(find.text('21–27 gru'), findsOneWidget);
      expect(find.text('na razie 1 trening'), findsOneWidget);
      await press(tester, 'Wyślij…');
      expect(sent().workouts, hasLength(4));
      expect(state().sent['plan-trenera']!.isWhole, isFalse);
    });

    testApp('przypomnienie pomija tydzień w trakcie, ale da się go dołączyć', (
      tester,
    ) async {
      train('A', 21);
      now = _day(22, 9);
      await open(tester);
      await press(tester, _button);
      expect(find.text('21–27 gru'), findsNothing);
      await tap(tester, find.text('Dołącz pozostałe tygodnie (1)'));
      await press(tester, 'Wyślij…');
      expect(sent().workouts, hasLength(4));
    });
  });

  testApp('plan bez treningów mówi, że nie ma co wysłać', (tester) async {
    await open(tester);
    await openMenu(tester);
    expect(find.textContaining('Nie ma jeszcze ukończonych'), findsOneWidget);
    expect(find.text('Wyślij…'), findsNothing);
  });

  testApp('bardzo długa wiadomość ma podpowiedź', (tester) async {
    final random = Random(1);
    for (final (name, day) in [('A', 14), ('B', 16), ('C', 18)]) {
      // Losowe litery, bo zwykły tekst dobrze się kompresuje.
      final comment = String.fromCharCodes([
        for (var i = 0; i < 3000; i++) 97 + random.nextInt(26),
      ]);
      history.saved.add(workoutFrom(plan, name, _day(day), comment: comment));
    }
    await open(tester);
    await press(tester, _button);
    await tester.scrollUntilVisible(
      find.textContaining('utnie, wyślij ją e-mailem'),
      1000,
      scrollable: find.byType(Scrollable).last,
    );
  });
}

/// Wysłane 11 grudnia, po ostatnim treningu tygodnia.
SentMark _markOf(int day) =>
    SentMark(week: TrainingWeek.of(_day(day)), at: _day(day, 20));
