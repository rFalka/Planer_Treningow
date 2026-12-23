import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/endurance_result.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/ui/file_exchange.dart';
import 'package:planer_treningow/ui/widgets/heart_rate_chart.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';
import 'package:planer_treningow/ui/workout_preview_screen.dart';

import '../endurance.dart';
import '../recordings.dart';
import 'fakes.dart';

final _stairs = endurance(
  '4 × 3 min, przerwa 2 min',
  name: 'Schody',
  warmUp: '5 min Z2',
  coolDown: '5 min Z1',
);
final _efforts = [(300, 0.4), ...intervalsOf(4, 180, rest: 120), (300, 0.2)];

Recording _recording() =>
    recordingOf(_efforts, start: DateTime.utc(2026, 12, 21, 17));

void main() {
  late FakeHistoryRepository history;
  late FakeFileExchange files;

  Future<void> open(
    WidgetTester tester,
    List<Exercise> exercises, {
    Uint8List? file,
  }) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    history = FakeHistoryRepository();
    files = FakeFileExchange()..toOpen = file;
    final workout = Workout(name: 'Wtorek', mainExercises: exercises);
    await tester.pumpWidget(
      FilesScope(
        files: files,
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => WorkoutPreviewScreen(
                    plan: TrainingPlan(
                      id: 'plan',
                      name: 'Plan',
                      workouts: [workout],
                    ),
                    workout: workout,
                    history: history,
                  ),
                ),
              ),
              child: const Text('Początek'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Początek'));
    await tester.pumpAndSettle();
  }

  const button = 'Mam ten trening w zegarku';

  Future<void> pick(WidgetTester tester) async {
    await tester.tap(find.text(button));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wybierz plik'));
    await tester.pumpAndSettle();
  }

  Finder number(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is NumberField && widget.label == label,
    ),
    matching: find.byType(TextField),
  );

  testWidgets('trening z samego zegarka trafia do historii', (tester) async {
    await open(tester, [_stairs], file: fitFileOf(_recording()));
    // Ktoś mógł mieć w toku zupełnie inny trening.
    const unfinished = {'workout': 'inny'};
    history.unfinishedJson = unfinished;
    await pick(tester);

    expect(find.text('Trening z zegarka'), findsOneWidget);
    expect(find.byType(HeartRateChart), findsOneWidget);
    expect(find.textContaining('Pierwszy wysiłek od 5:0'), findsOneWidget);
    expect(find.textContaining('Zapis obejmuje'), findsNothing);
    expect(find.textContaining('słabo pasuje'), findsNothing);

    await tester.ensureVisible(number('Prędkość (km/h)'));
    await tester.enterText(number('Prędkość (km/h)'), '12,5');
    await tester.ensureVisible(find.byTooltip('RPE 8: ciężko'));
    await tester.tap(find.byTooltip('RPE 8: ciężko'));
    await tester.tap(find.text('Zapisz w historii'));
    await tester.pumpAndSettle();

    expect(find.text('Trening ukończony'), findsOneWidget);
    final saved = history.saved.single;
    final result = saved.logs.single.results.single as EnduranceResult;
    expect(result.laps, hasLength(9));
    expect(result.output, 12.5);
    expect(result.effort, 8);
    expect(saved.origin!.workoutName, 'Wtorek');
    expect(saved.heartRate, isNotNull);
    expect(history.unfinishedJson, same(unfinished));

    // Podsumowanie wraca od razu do początku, a nie do podglądu.
    await tester.tap(find.text('Wróć do treningów'));
    await tester.pumpAndSettle();
    expect(find.text('Początek'), findsOneWidget);
  });

  testWidgets('protokół można przesunąć', (tester) async {
    await open(tester, [_stairs], file: fitFileOf(_recording()));
    await pick(tester);
    String start() =>
        tester.widget<Text>(find.textContaining('Pierwszy wysiłek od')).data!;
    final before = start();
    await tester.ensureVisible(find.byTooltip('Przesuń o 5 s wcześniej'));
    await tester.tap(find.byTooltip('Przesuń o 5 s wcześniej'));
    await tester.pumpAndSettle();
    expect(start(), before, reason: 'plan zaczyna się razem z zapisem');
  });

  testWidgets('ten sam plik drugi raz mówi, że wynik już jest', (tester) async {
    await open(tester, [_stairs], file: fitFileOf(_recording()));
    await pick(tester);
    await tester.tap(find.text('Zapisz w historii'));
    await tester.pumpAndSettle();
    final past = List<CompletedWorkout>.of(history.saved);

    await tester.pumpWidget(const SizedBox());
    await open(tester, [_stairs], file: fitFileOf(_recording()));
    history.saved.addAll(past);
    await pick(tester);
    await tester.tap(find.text('Zapisz w historii'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ten trening ma już wynik'), findsOneWidget);
    expect(history.saved, hasLength(1));
  });

  testWidgets('z kilku protokołów wybiera się ten z pliku', (tester) async {
    final bike = endurance(
      '20 min Z2',
      name: 'Rower',
      warmUp: '',
      coolDown: '',
    );
    await open(tester, [bike, _stairs], file: fitFileOf(_recording()));
    await pick(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Schody'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zapisz w historii'));
    await tester.pumpAndSettle();
    expect(history.saved.single.logs.single.exerciseName, 'Schody');
  });

  testWidgets('zły plik i rezygnacja nic nie zmieniają', (tester) async {
    await open(tester, [_stairs]);
    await pick(tester);
    // Bez pliku zostaje opis, skąd go wziąć.
    expect(find.textContaining('connect.garmin.com'), findsOneWidget);

    files.toOpen = Uint8List.fromList([1, 2, 3]);
    await tester.tap(find.text('Wybierz plik'));
    await tester.pumpAndSettle();
    expect(find.textContaining('connect.garmin.com'), findsOneWidget);
    expect(find.textContaining('.fit'), findsWidgets);

    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(find.text('Rozpocznij trening'), findsOneWidget);
    expect(history.saved, isEmpty);
  });

  testWidgets('plik bez daty mówi, czemu nie da się go dodać', (tester) async {
    await open(
      tester,
      [_stairs],
      file: fitFileOf(
        recordingOf(_efforts, start: DateTime.utc(1990, 1, 1, 12)),
      ),
    );
    await pick(tester);
    expect(find.textContaining('nie zapisał w tym pliku daty'), findsOneWidget);
    expect(find.text('Rozpocznij trening'), findsOneWidget);
  });

  testWidgets('sama siłownia nie pyta o zegarek', (tester) async {
    await open(tester, [
      StrengthExercise(name: 'Squat', reps: IntRange.exactly(5)),
    ]);
    expect(find.text(button), findsNothing);
  });
}
