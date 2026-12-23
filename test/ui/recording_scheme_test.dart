import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/workout_scheme.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/ui/recording/parts_card.dart';

import '../endurance.dart';
import '../recordings.dart';
import 'recording_tool.dart';

/// Schody w układzie z notatki autora: 6 min, 4 × 4 min z przerwami 3 min
/// i 9 min rozchodzenia. Każda zmiana poziomu kilka sekund po czasie.
final _stairs = recordingOf(
  [(367, 0.3), ...intervalsOf(4, 240, rest: 180), (533, 0.3)],
  activity: Activity.stairs,
  channels: const {Channel.heartRate, Channel.cadence},
);

void main() {
  String textIn(WidgetTester tester, String label) => tester
      .widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, label),
          matching: find.byType(TextField),
        ),
      )
      .controller!
      .text;

  Finder rowOf(String name) => find.ancestor(
    of: find.descendant(of: find.byType(PartsCard), matching: find.text(name)),
    matching: find.byType(InkWell),
  );

  /// Teksty z wiersza tabeli, od lewej.
  List<String> cellsOf(WidgetTester tester, String name) => [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: rowOf(name), matching: find.byType(Text)),
    ))
      text.data!,
  ];

  testWidgets('gotowy schemat dzieli cały trening na części', (tester) async {
    final tool = await RecordingTool.showing(tester, _stairs);
    await tool.tapText('Schemat');
    await tool.tapText('Wybierz schemat');
    await tool.tapText('Norweski 4 × 4');

    expect(textIn(tester, 'Rozgrzewka (opcjonalnie)'), '6 min');
    expect(textIn(tester, 'Część główna'), '4 × 4 min, przerwa 3 min');
    expect(textIn(tester, 'Rozchodzenie (opcjonalnie)'), '9 min');
    expect(find.textContaining('4 z 4, pierwszy od 6:0'), findsOneWidget);

    final [_, warmUp, ...] = cellsOf(tester, 'Rozgrzewka');
    expect(warmUp, matches(RegExp(r'^(5:5\d|6:0\d)$')));
    expect(cellsOf(tester, 'Przerwy')[1], matches(RegExp(r'^(8:5\d|9:0\d)$')));
    expect(cellsOf(tester, 'Rozchodzenie').last, isNot('–'));
  });

  testWidgets('dotknięta część zaznacza się na wykresie', (tester) async {
    final tool = await RecordingTool.showing(tester, _stairs);
    await tool.tap(rowOf('Rozchodzenie'));
    expect(
      find.textContaining(RegExp(r'^Zaznaczenie · 31:\d\d–40:00$')),
      findsOneWidget,
    );
  });

  testWidgets('granice mogą trzymać się czasów ze schematu', (tester) async {
    final tool = await RecordingTool.showing(tester, _stairs);
    await tool.tapText('Schemat');
    await tool.tapText('Wybierz schemat');
    await tool.tapText('Norweski 4 × 4');
    await tool.tap(find.byType(SwitchListTile));
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    // Wszystkie cztery i średnia.
    expect(find.text('4:00'), findsNWidgets(5));
  });

  testWidgets('własny schemat zapisuje się i daje usunąć', (tester) async {
    final tool = await RecordingTool.showing(tester, _stairs);
    await tool.tapText('Schemat');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Część główna'),
      '4 x 4 min, 3 min',
    );
    await tool.tapText('Zapisz schemat');
    await tester.enterText(find.byType(TextField).last, 'Schody w piątek');
    await tool.tap(find.widgetWithText(FilledButton, 'Zapisz'));
    expect(find.textContaining('„Schody w piątek”'), findsOneWidget);

    await tool.tapText('Wybierz schemat');
    expect(find.text('Moje'), findsOneWidget);
    await tool.tap(find.byTooltip('Usuń schemat Schody w piątek'));
    expect(find.text('Moje'), findsNothing);
  });

  testWidgets('na liście są też protokoły z planów', (tester) async {
    final tool = await RecordingTool.showing(
      tester,
      _stairs,
      plans: [
        TrainingPlan(
          id: 'kondycja',
          name: 'Kondycja',
          workouts: [
            Workout(
              name: 'Wtorek',
              mainExercises: [
                endurance(
                  '4 × 4 min Z5, 3 min',
                  name: 'Schody Z5',
                  warmUp: '6 min Z2',
                  coolDown: '',
                ),
              ],
            ),
          ],
        ),
      ],
    );
    await tool.tapText('Schemat');
    await tool.tapText('Wybierz schemat');
    expect(find.text('Z moich planów'), findsOneWidget);
    await tool.tapText('Schody Z5');
    expect(textIn(tester, 'Część główna'), '4 × 4 min Z5, przerwa 3 min');
    expect(find.textContaining('4 z 4'), findsOneWidget);
  });

  testWidgets('zapamiętany schemat jest pierwszy na liście', (tester) async {
    final tool = await RecordingTool.showing(
      tester,
      _stairs,
      settings: const AppSettings().withScheme(
        WorkoutScheme('Moje 4 × 4', parseProtocol('4 × 4 min, 3 min')),
      ),
    );
    await tool.tapText('Schemat');
    await tool.tapText('Wybierz schemat');
    final own = tester.getTopLeft(find.text('Moje 4 × 4')).dy;
    expect(own, lessThan(tester.getTopLeft(find.text('Norweski 4 × 4')).dy));
  });
}
