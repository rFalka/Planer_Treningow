import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/time_range.dart';
import 'package:planer_treningow/ui/recording/efficiency_card.dart';
import 'package:planer_treningow/ui/recording/effort_scatter.dart';
import 'package:planer_treningow/ui/recording/terrain_cards.dart';
import 'package:planer_treningow/ui/widgets/time_chart.dart';

import '../recordings.dart';
import 'recording_tool.dart';

void main() {
  final intervals = recordingOf([
    (600, 0.5),
    ...intervalsOf(6, 180, rest: 180),
    (420, 0.4),
  ], zones: HeartRateZones.fromMax(195));

  group('wskaźniki pracy', () {
    testWidgets('w interwałach porównują drugi z ostatnim', (tester) async {
      final tool = await RecordingTool.showing(tester, intervals);
      await tool.tapText('Wskaźniki');
      expect(find.text('Tętno względem tempa'), findsOneWidget);
      expect(find.text('Droga na uderzenie'), findsOneWidget);
      expect(find.text('Zmiana od 2. interwału'), findsOneWidget);
      // Tempo było stałe, więc punkty leżałyby jeden na drugim.
      expect(find.byType(EffortScatter), findsNothing);
      // Bez uwag nie ma też pustego wiersza pod kartą.
      expect(
        find.descendant(
          of: find.byType(EfficiencyCard),
          matching: find.text(''),
        ),
        findsNothing,
      );
    });

    testWidgets('w ciągłym biegu porównują połowy i pokazują technikę', (
      tester,
    ) async {
      final tool = await RecordingTool.showing(tester, hillyRun());
      await tool.tapText('Wskaźniki');
      expect(find.text('Zmiana w 2. połowie'), findsOneWidget);
      expect(find.byType(EffortScatter), findsOneWidget);
      expect(find.text('Kadencja (kroków/min)'), findsOneWidget);
      expect(find.text('Długość kroku (m)'), findsOneWidget);
      expect(
        find.text('w pierwszej ćwiartce 176, w ostatniej 168'),
        findsOneWidget,
      );
    });

    testWidgets('z równego wysiłku na schodach jest VO2max', (tester) async {
      await RecordingTool.showing(
        tester,
        Recording(
          activity: Activity.stairs,
          start: DateTime.utc(2026, 12, 21, 17),
          zones: HeartRateZones.fromMax(195),
          channels: {
            Channel.cadence: List.filled(1500, 90),
            Channel.heartRate: List.filled(1500, 170),
          },
        ),
      );
      expect(find.text('Szacowany VO2max'), findsOneWidget);
      // 90 kroków po 20 cm.
      expect(
        find.textContaining('Z wysiłku: 18,0 m w górę na minutę'),
        findsOneWidget,
      );
    });

    testWidgets('z mocy jest moc znormalizowana i praca', (tester) async {
      final tool = await RecordingTool.showing(
        tester,
        recordingOf(
          const [(1200, 0.6), (600, 0.9), (600, 0.4)],
          activity: Activity.cycling,
          channels: const {Channel.heartRate, Channel.power},
        ),
      );
      expect(find.text('Tętno względem mocy'), findsOneWidget);
      expect(find.text('Średnia moc'), findsOneWidget);
      expect(find.text('Moc znormalizowana'), findsOneWidget);
      await tool.tapText('Jak to liczymy');
      expect(find.textContaining('Sposób Coggana'), findsOneWidget);
      expect(find.textContaining('Minettiego'), findsNothing);
      expect(find.textContaining('Zegarek liczy kroki'), findsNothing);
    });
  });

  testWidgets('dotknięty najlepszy wynik zaznacza swój fragment', (
    tester,
  ) async {
    final tool = await RecordingTool.showing(tester, intervals);
    await tool.tapText('Wskaźniki');
    expect(find.text('Najlepsze odcinki'), findsOneWidget);
    final row = find.ancestor(
      of: find.text('1 min'),
      matching: find.byType(Row),
    );
    await tool.tap(
      find.descendant(of: row.first, matching: find.byType(InkWell)).first,
    );
    final selection = tester
        .widget<TimeChart>(find.byType(TimeChart).first)
        .selection!;
    expect(selection.length, const Duration(minutes: 1));
    expect(find.textContaining('Zaznaczenie · '), findsOneWidget);
  });

  group('trasa', () {
    testWidgets('ma kształt, przewyższenie i tempo po płaskim', (tester) async {
      final tool = await RecordingTool.showing(tester, hillyRun());
      await tool.tapText('Trasa');
      expect(find.byType(RouteCard), findsOneWidget);
      expect(find.text('W górę'), findsOneWidget);
      // Trzy pełne okrążenia i kawałek, po 30 m w górę na każdym.
      expect(find.textContaining(RegExp(r'^9\d m$')), findsWidgets);
      expect(find.text('Tempo po płaskim'), findsOneWidget);
      for (final name in ['Tętno', 'Wysokość']) {
        await tool.tap(
          find.descendant(
            of: find.byType(RouteCard),
            matching: find.text(name),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('na maszynie nie ma takiej zakładki', (tester) async {
      await RecordingTool.showing(tester, intervals);
      expect(find.text('Trasa'), findsNothing);
    });
  });

  group('korekta zapisu', () {
    testWidgets('przycięcie zostawia zaznaczenie i daje się cofnąć', (
      tester,
    ) async {
      final tool = await RecordingTool.showing(tester, intervals);
      await tool.dragOnChart(from: 0.3, to: 0.8);
      await tool.tapText('Przytnij do zaznaczenia');
      expect(find.text('Zapis jest przycięty'), findsOneWidget);
      expect(find.textContaining('· 50:00'), findsNothing);
      expect(find.textContaining('Zaznaczenie · '), findsNothing);
      await tool.tapText('Cofnij');
      expect(find.text('Zapis jest przycięty'), findsNothing);
      expect(find.textContaining('· 50:00'), findsOneWidget);
    });

    testWidgets('do kilku sekund daje komunikat', (tester) async {
      final tool = await RecordingTool.showing(tester, intervals);
      for (var zoom = 0; zoom < 3; zoom++) {
        await tool.dragOnChart(from: 0.5, to: 0.8);
        await tool.tapText('Przybliż');
      }
      await tool.dragOnChart(from: 0.5, to: 0.6);
      await tool.tapText('Przytnij do zaznaczenia');
      expect(find.text('Zostaw co najmniej 30 s zapisu.'), findsOneWidget);
      expect(find.text('Zapis jest przycięty'), findsNothing);
    });

    testWidgets('skoki tętna usuwa się i przywraca', (tester) async {
      final beats = [...intervals.valuesOf(Channel.heartRate)];
      for (var second = 1000; second < 1006; second++) {
        beats[second] = 230;
      }
      final tool = await RecordingTool.showing(
        tester,
        intervals.withChannel(Channel.heartRate, beats),
      );
      expect(find.text('Nagłe skoki tętna'), findsOneWidget);
      expect(find.textContaining('1 skok, razem 6 s'), findsOneWidget);
      // W liczbach pod wykresem i w częściach treningu.
      expect(find.text('230'), findsNWidgets(2), reason: 'maksymalne');
      await tool.tapText('Usuń');
      expect(find.text('Skoki tętna usunięte'), findsOneWidget);
      expect(find.text('230'), findsNothing);
      await tool.tapText('Cofnij');
      expect(find.text('230'), findsNWidgets(2));
    });

    testWidgets('długie skoki liczy w minutach', (tester) async {
      await RecordingTool.showing(
        tester,
        Recording(
          activity: Activity.treadmill,
          start: DateTime.utc(2026, 12, 21, 17),
          channels: {
            Channel.speed: List.filled(2400, 3),
            // Co 200 s przez 10 s.
            Channel.heartRate: [
              for (var second = 0; second < 2400; second++)
                second >= 200 && second % 200 < 10 ? 230 : 150,
            ],
          },
        ),
      );
      expect(find.textContaining('11 skoków, razem 1:50 min'), findsOneWidget);
    });

    testWidgets('przy złym pasie można wziąć tętno z nadgarstka', (
      tester,
    ) async {
      final wrist = intervals.valuesOf(Channel.heartRate);
      final tool = await RecordingTool.showing(
        tester,
        intervals.withChannel(Channel.wristHeartRate, wrist).withChannel(
          Channel.heartRate,
          [for (final beats in wrist) beats - 25],
        ),
      );
      expect(find.text('Pas i nadgarstek się nie zgadzają'), findsOneWidget);
      expect(find.textContaining('średnio o 25'), findsOneWidget);
      await tool.tapText('Weź z nadgarstka');
      expect(find.text('Tętno z nadgarstka'), findsOneWidget);
      expect(find.text('Pas i nadgarstek się nie zgadzają'), findsNothing);
      await tool.tapText('Cofnij');
      expect(find.text('Pas i nadgarstek się nie zgadzają'), findsOneWidget);
    });

    testWidgets('nagła zmiana tętna mówi, co jest przez nią za niskie', (
      tester,
    ) async {
      await RecordingTool.showing(
        tester,
        Recording(
          activity: Activity.treadmill,
          start: DateTime.utc(2026, 12, 21, 17),
          channels: {
            Channel.speed: List.filled(1200, 3),
            Channel.heartRate: [
              ...List.filled(441, 141),
              ...List.filled(759, 192),
            ],
          },
        ),
      );
      expect(find.text('Tętno nagle przeskoczyło'), findsOneWidget);
      final note = tester.widget<Text>(find.textContaining('zrobiło się')).data;
      expect(note, startsWith('O 7:16 w kilka sekund z 141 zrobiło się 192'));
      expect(note, endsWith('w wysokich strefach mogą być za niskie.'));
    });

    testWidgets('za niskie tętno maksymalne da się od razu zmienić', (
      tester,
    ) async {
      final tool = await RecordingTool.showing(
        tester,
        recordingOf([
          (600, 0.5),
          ...intervalsOf(3, 180, rest: 180),
        ], zones: HeartRateZones.fromMax(170)),
      );
      expect(find.text('Tętno ponad maksymalne'), findsOneWidget);
      await tool.tapText('Zmień strefy');
      expect(find.text('Których stref użyć?'), findsOneWidget);
    });

    testWidgets('podwójne kroki na schodach wracają na życzenie', (
      tester,
    ) async {
      final stairs = recordingOf(
        [(300, 0.5), ...intervalsOf(4, 240, rest: 180)],
        activity: Activity.stairs,
        channels: const {Channel.heartRate},
      );
      final tool = await RecordingTool.showing(
        tester,
        stairs.withChannel(Channel.cadence, [
          for (var second = 0; second < stairs.seconds; second++)
            second ~/ 7 % 3 == 0 ? 180 : 90,
        ]),
      );
      expect(find.text('Kroki poprawione'), findsOneWidget);
      await tool.tapText('Cofnij');
      expect(find.text('Kroki jak w pliku'), findsOneWidget);
      await tool.tapText('Popraw');
      expect(find.text('Kroki poprawione'), findsOneWidget);
    });
  });

  testWidgets('po angielsku i dużą czcionką wszystko się mieści', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => currentLanguage = Language.polish);
    final tool = await RecordingTool.showing(
      tester,
      hillyRun(),
      settings: const AppSettings(language: Language.english),
    );
    tool.expectEnglish();
    await tool.tapText('How we work it out');
    tool.expectEnglish();
    await tool.tapText('Route');
    tool.expectEnglish();
    await tool.choose(fitFileOf(intervals));
    tool.expectEnglish();
    await tool.tapText('Metrics');
    tool.expectEnglish();
  });
}
