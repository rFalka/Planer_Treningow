import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/plan_repository.dart';
import 'package:planer_treningow/data/results_share.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/tempo.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';

import '../client_results.dart';
import 'fakes.dart';

final _polishLetters = RegExp('[ąćęłńóśźżĄĆĘŁŃÓŚŹŻ„]');

/// Najwęższy telefon: angielskie teksty też muszą się zmieścić.
const _narrowPhone = Size(320, 640);

/// Plan z każdym rodzajem ćwiczenia, żeby pokazać jak najwięcej tekstów.
final _plan = TrainingPlan(
  id: 'full',
  name: 'Full plan',
  description: 'Block 1',
  source: PlanSource(
    originId: 'full',
    author: 'Coach',
    sharedAt: DateTime(2026, 12, 1),
  ),
  workouts: [
    Workout(
      name: 'Workout A',
      warmUp: [
        TimedExercise(name: 'Plank', duration: const Duration(seconds: 30)),
      ],
      mainExercises: [
        StrengthExercise(
          name: 'Squat',
          reps: IntRange.parse('5-8'),
          sets: 3,
          rest: const Duration(minutes: 3),
          tracksWeight: true,
          rampUp: RampUp.parse('10 bar, 6 @ 60%', barKg: 20),
          reserveTargets: const [2, 1, 1],
          notes: const ['Stand tall'],
          tempo: Tempo.parse('30x1'),
        ),
        StrengthExercise(
          name: 'Pull-up',
          reps: IntRange.parse('5'),
          sets: 2,
          tracksWeight: true,
          usesBodyweight: true,
          perSide: true,
        ),
        DistanceExercise(
          name: 'Carry',
          lengths: IntRange.parse('2'),
          lengthMeters: 10,
        ),
      ],
    ),
  ],
  fixedTests: [
    TestDay(
      date: DateTime(2026, 12, 30),
      taper: TaperMode.days7,
      exercises: [TestedExercise(name: 'Squat', kind: TestKind.oneRepMax)],
    ),
  ],
);

void main() {
  final now = DateTime(2026, 12, 22, 18);
  late FakePlanRepository plans;
  late FakeHistoryRepository history;
  late FakeClientRepository clients;
  late FakeSettingsRepository saved;
  late FakeTextSharing sharing;

  setUp(() {
    clients = FakeClientRepository();
    sharing = FakeTextSharing();
    // Pliki zapamiętane w poprzednim teście nigdy by się nie wczytały.
    rootBundle.clear();
    plans = FakePlanRepository([_plan]);
    saved = FakeSettingsRepository();
    history = FakeHistoryRepository();
    for (var week = 5; week >= 1; week--) {
      final day = now.subtract(Duration(days: 7 * week));
      history.saved.add(
        CompletedWorkout(
          workoutName: 'Workout A',
          startedAt: day,
          finishedAt: day.add(const Duration(hours: 1)),
          bodyWeightKg: 80,
          logs: [
            ExerciseLog(
              exerciseName: 'Squat',
              results: [
                for (var set = 0; set < 3; set++)
                  SetResult(
                    measure: Measure.reps,
                    value: 5,
                    weightKg: 102.5 - 2.5 * week,
                    reserve: 2,
                  ),
              ],
            ),
          ],
        ),
      );
    }
  });
  tearDown(() => currentLanguage = Language.polish);

  Future<void> open(
    WidgetTester tester, {
    AppSettings? settings,
    Size screen = const Size(412, 892),
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlannerApp(
        plans: plans,
        samples: AssetPlanRepository(rootBundle),
        history: history,
        clients: clients,
        settings: SettingsController(saved, settings ?? const AppSettings()),
        sharing: sharing,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Teksty i podpisy przycisków z całego ekranu, także spod przewinięcia.
  void expectEnglish(WidgetTester tester, String screen) {
    final texts = [
      for (final widget in tester.widgetList<RichText>(find.byType(RichText)))
        widget.text.toPlainText(),
      for (final widget in tester.widgetList<Tooltip>(find.byType(Tooltip)))
        widget.message ?? '',
    ];
    expect(
      texts.where(_polishLetters.hasMatch),
      isEmpty,
      reason: 'Polski tekst na ekranie: $screen',
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is NumberField && widget.label == label,
    ),
    matching: find.byType(TextField),
  );

  const english = AppSettings(language: Language.english);

  testWidgets('na telefonie w innym języku startuje po angielsku', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(
      () => tester.platformDispatcher.localeTestValue = const Locale('pl'),
    );
    await open(tester);
    expect(find.text('Workouts'), findsWidgets);
    expect(find.text('Sample plan'), findsOneWidget);
  });

  testWidgets('zmiana języka działa od razu i zostawia otwarty ekran', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.byTooltip('Ustawienia'));
    await tester.scrollUntilVisible(find.text('English'), 200);
    await tap(tester, find.text('English'));
    expect(saved.value.language, Language.english);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Same as phone'), findsOneWidget);

    await back(tester);
    expect(find.text('Sample plan'), findsOneWidget);
    expect(find.text('General strength 2× a week'), findsOneWidget);

    await tap(tester, find.byTooltip('Settings'));
    await tester.scrollUntilVisible(find.text('Same as phone'), 200);
    await tap(tester, find.text('Same as phone'));
    expect(saved.value.language, isNull);
    await back(tester);
    expect(find.text('Przykładowy plan'), findsOneWidget);
    expect(find.text('Siła ogólna 2× w tygodniu'), findsOneWidget);
  });

  testWidgets('angielskie ekrany nie mają polskich tekstów', (tester) async {
    // Plan od trenera i własny mają na liście inne przyciski.
    plans = FakePlanRepository([_plan.ownCopy(id: 'own', name: 'Mine'), _plan]);
    await withClock(Clock.fixed(now), () async {
      await open(tester, settings: english, screen: _narrowPhone);
      expectEnglish(tester, 'lista planów');

      await tap(tester, find.text('Workout A'));
      expectEnglish(tester, 'podgląd treningu');
      await back(tester);

      await tap(tester, find.text('Edit'));
      expectEnglish(tester, 'edycja planu');
      await tap(tester, find.text('Workout A'));
      expectEnglish(tester, 'edycja treningu: rozgrzewka');
      await tap(tester, find.text('Main part (3)'));
      expectEnglish(tester, 'edycja treningu: część główna');
      await tap(tester, find.text('Squat'));
      expectEnglish(tester, 'edycja ćwiczenia');
      await back(tester);
      await back(tester);
      await back(tester);

      await tap(tester, find.text('Progress'));
      expectEnglish(tester, 'postępy: treningi');
      await tap(tester, find.text('Exercises'));
      expectEnglish(tester, 'postępy: ćwiczenia');
      await tap(tester, find.text('Squat'));
      expectEnglish(tester, 'postępy ćwiczenia');
      await back(tester);
      await tap(tester, find.text('Body weight'));
      expectEnglish(tester, 'masa ciała');

      await tap(tester, find.text('Tools'));
      expectEnglish(tester, 'narzędzia');
      await tap(tester, find.text('1RM calculator'));
      expectEnglish(tester, 'kalkulator 1RM');
      await back(tester);
      await tap(tester, find.text('Plate calculator'));
      expectEnglish(tester, 'kalkulator talerzy');
      await back(tester);

      await tap(tester, find.text('Workouts'));
      await tap(tester, find.byTooltip('Settings'));
      for (var i = 0; i < 6; i++) {
        final shown = {
          for (final text in tester.widgetList<Text>(find.byType(Text)))
            text.data,
        }..remove('Polski');
        expect(shown.nonNulls.where(_polishLetters.hasMatch), isEmpty);
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await tester.pumpAndSettle();
      }
    });
  });

  testWidgets('kreator z komórek nie ma polskich tekstów', (tester) async {
    plans = FakePlanRepository([
      TrainingPlan(
        id: 'own',
        name: 'Mine',
        blocks: [
          PlanBlock(weeks: 4, workouts: [Workout(name: 'A')]),
        ],
      ),
    ]);
    await open(tester, settings: english, screen: _narrowPhone);
    await tap(tester, find.text('Edit'));
    await tap(tester, find.text('Block 1'));
    await tap(tester, find.text('A'));
    await tap(tester, find.text('Main part (0)'));

    await tap(tester, find.text('Exercise'));
    await tap(tester, find.text('Add a warm-up set'));
    await tap(tester, find.text('Add a warm-up set'));
    await tap(tester, find.text('Save'));
    expect(find.text('1 to 99.'), findsNWidgets(2));
    expectEnglish(tester, 'serie rozgrzewkowe z błędami');
    await tap(tester, find.byTooltip('Unit: %'));
    expectEnglish(tester, 'jednostki ciężaru');
    await back(tester);
    await tap(tester, find.text('Paste'));
    expectEnglish(tester, 'wklejanie serii rozgrzewkowych');
    await back(tester);
    await back(tester);
    expectEnglish(tester, 'pytanie o zmiany');
    await tap(tester, find.text('Discard'));

    await tap(tester, find.text('Add an endurance workout'));
    await tap(tester, find.text('Add a warm-up element'));
    await tap(tester, find.text('Add a cooldown element'));
    await tap(tester, find.text('Add a main part element'));
    expectEnglish(tester, 'układy');
    await tap(tester, find.text('From studies'));
    expectEnglish(tester, 'protokoły z badań');
    await tap(tester, find.text('Norwegian 4 × 4'));
    await tap(tester, find.bySemanticsLabel('Week 3'));
    await tap(tester, find.byTooltip('Intervals: more'));
    expect(find.text('Remove change'), findsOneWidget);
    expectEnglish(tester, 'zmiana w tygodniu');
    await tap(tester, find.bySemanticsLabel('Intensity: Work'));
    expectEnglish(tester, 'intensywność');
    await tap(tester, find.text('watts'));
    await tap(tester, find.text('Set'));
    expectEnglish(tester, 'intensywność z błędem');
    await back(tester);
    await tap(tester, find.text('Save'));
    expect(find.text('Enter the length.'), findsNWidgets(2));
    expectEnglish(tester, 'protokół z błędami');
    await tap(tester, find.text('Paste a protocol from PDF'));
    expectEnglish(tester, 'wklejanie protokołu');
  });

  testWidgets('trening po angielsku nie ma polskich tekstów', (tester) async {
    await withClock(Clock.fixed(now), () async {
      await open(tester, settings: english, screen: _narrowPhone);
      await tap(tester, find.byTooltip('Start: Workout A'));
      expectEnglish(tester, 'masa ciała przed treningiem');
      await tap(tester, find.text('Start workout'));
      expectEnglish(tester, 'ćwiczenie na czas');
      expect(find.text('Get ready time'), findsOneWidget);

      Future<void> next() async {
        await tester.fling(find.byType(PageView), const Offset(-200, 0), 1000);
        await tester.pumpAndSettle();
      }

      await next();
      expect(find.text('Set 1 of 3'), findsOneWidget);
      expectEnglish(tester, 'ćwiczenie siłowe');
      await tester.enterText(field('Reps'), '6');
      await tester.enterText(field('Weight (kg)'), '100');
      await tester.tap(find.text('Save set'));
      await tester.pump(const Duration(seconds: 1));
      expectEnglish(tester, 'po serii');
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      await next();
      expectEnglish(tester, 'ćwiczenie na stronę');
      await next();
      expectEnglish(tester, 'ćwiczenie na dystans');

      await tap(tester, find.byTooltip('Finish workout'));
      expectEnglish(tester, 'pytanie na koniec');
      await tap(tester, find.text('Finish and save'));
      expect(find.text('Workout complete'), findsOneWidget);
      expectEnglish(tester, 'podsumowanie');
    });
  });

  testWidgets('wyniki dla trenera i u trenera nie mają polskich tekstów', (
    tester,
  ) async {
    final plan = receivedPlan(name: 'Strength', author: 'Coach');
    plans = FakePlanRepository([plan]);
    history = FakeHistoryRepository()
      ..saved.addAll([
        workoutFrom(plan, 'A', DateTime(2026, 12, 7, 18), bodyWeightKg: 80),
        workoutFrom(plan, 'C', DateTime(2026, 12, 11, 18), comment: 'Easy'),
      ]);
    // Jeden tydzień z opuszczonym treningiem, drugi cały bez treningu.
    await withClock(Clock.fixed(now), () async {
      await open(tester, settings: english, screen: _narrowPhone);
      expectEnglish(tester, 'przypomnienie o wynikach');
      await tap(tester, find.text('Review and send'));
      expect(find.text('Weekly summary'), findsOneWidget);
      expectEnglish(tester, 'podsumowanie tygodnia: początek');
      await tap(tester, find.text('Other…'));
      expectEnglish(tester, 'inny powód');
      await tester.enterText(find.byType(TextField), 'Trip');
      await tap(tester, find.text('Save'));
      expect(find.text('Trip'), findsOneWidget);

      Future<void> scrollTo(String text) async {
        await tester.scrollUntilVisible(
          find.text(text),
          80,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        expectEnglish(tester, 'podsumowanie tygodnia: $text');
      }

      await scrollTo('Easy');
      await tap(tester, find.text('Easy'));
      expectEnglish(tester, 'komentarz');
      await tap(tester, find.text('Cancel'));
      await scrollTo('Signature');
      await scrollTo('Also send body weight');
      await scrollTo('Remind me every week');

      await tap(tester, find.text('Send…'));
      expectEnglish(tester, 'podpis do wyników');
      await tester.enterText(find.byType(TextField), 'Ann');
      await tester.pump();
      await tap(tester, find.text('Save'));
      expect(sharing.sent, startsWith('Workout results: Ann, 7–20 Dec.'));
      // Nazwa aplikacji zostaje po polsku.
      final message = sharing.sent!.replaceAll('Planer Treningów', '');
      expect(_polishLetters.hasMatch(message), isFalse);

      // Te same wyniki u trenera.
      sharing.clipboard = sharing.sent;
      await tap(tester, find.byTooltip('Paste a code'));
      await tap(tester, find.text('Paste from clipboard'));
      expectEnglish(tester, 'wyniki z kodu');
      await tap(tester, find.text('Add the client'));
      expectEnglish(tester, 'tygodnie podopiecznego');
      expect(find.text('Easy'), findsOneWidget);
      await tap(tester, find.text('Exercises'));
      expectEnglish(tester, 'ćwiczenia podopiecznego');
      await tap(tester, find.byTooltip('More'));
      expectEnglish(tester, 'menu podopiecznego');
      await tap(tester, find.text('Delete'));
      expectEnglish(tester, 'usuwanie podopiecznego');
      await tap(tester, find.text('Cancel'));
      await back(tester);
      await tap(tester, find.text('Clients'));
      expectEnglish(tester, 'podopieczni');

      // Ta sama osoba z innego telefonu.
      sharing.clipboard = resultsMessage(
        ClientReport(
          senderId: 'new-phone',
          name: 'Ann',
          sentAt: now,
          workouts: [workoutFrom(plan, 'A', DateTime(2026, 12, 21, 8))],
        ),
        describeWeeks: formatWeeks,
      );
      await tap(tester, find.byTooltip('Paste results'));
      await tap(tester, find.text('Paste from clipboard'));
      expect(find.text('Add to: Ann'), findsOneWidget);
      expectEnglish(tester, 'wybór osoby');
    });
  });

  testWidgets('dzień treningu po angielsku', (tester) async {
    plans = FakePlanRepository([
      TrainingPlan(id: 'own', name: 'Mine', workouts: receivedPlan().workouts),
    ]);
    await open(tester, settings: english, screen: _narrowPhone);
    expect(find.text('Wednesday'), findsOneWidget);
    await tap(tester, find.text('Edit'));
    await tap(tester, find.text('B'));
    await tap(tester, find.byTooltip('Rename'));
    expectEnglish(tester, 'nazwa i dzień treningu');
    expect(find.text('We'), findsOneWidget);
  });
}
