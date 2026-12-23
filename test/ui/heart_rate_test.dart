import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/data/results_share.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/weekday.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/file_exchange.dart';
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

  setUp(() {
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
    tester.view.physicalSize = const Size(412, 1100);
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
        clients: FakeClientRepository(),
        settings: SettingsController(settings, settings.value),
        files: files,
        sharing: sharing,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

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
      await openTab(tester, 'Postępy');
      await press(tester, 'Bieganie');
      await press(tester, _attach);
      expect(
        find.textContaining('Trener zobaczy tętno po wysłaniu'),
        findsOneWidget,
      );
      await choose(tester, _file());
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
      now = now.add(const Duration(minutes: 1));
      await press(tester, 'Wyślij…');
      expect(sent().heartRate, isNotNull);
      // Nic już nie czeka, choć plik jest późniejszy niż otwarcie ekranu.
      expect(find.text('Podsumuj i wyślij'), findsNothing);
    });
  });
}
