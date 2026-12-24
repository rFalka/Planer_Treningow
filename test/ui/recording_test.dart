import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/recording_analysis.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/recording/interval_numbers_card.dart';
import 'package:planer_treningow/ui/widgets/interval_heart_rate_cards.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';
import 'package:planer_treningow/ui/widgets/time_chart.dart';

import '../recordings.dart';
import 'cells.dart';
import 'recording_tool.dart';

void main() {
  /// 6 × 3 min z rozgrzewką 10 min i rozchodzeniem 7 min.
  final run = recordingOf(
    [(600, 0.5), ...intervalsOf(6, 180, rest: 180), (420, 0.4)],
    channels: const {Channel.heartRate, Channel.speed, Channel.cadence},
    zones: HeartRateZones.fromMax(195),
  );

  testWidgets('plik daje podsumowanie, wykresy i znalezione interwały', (
    tester,
  ) async {
    final tool = RecordingTool(tester);
    await tool.open();
    expect(find.textContaining('nigdzie się nie zapisuje'), findsOneWidget);
    await tool.choose(fitFileOf(run));

    expect(find.text('Bieg'), findsOneWidget);
    expect(find.textContaining('· 50:00'), findsOneWidget);
    expect(find.text('Dystans'), findsOneWidget);
    // Na początek widać dwa wykresy, a trzeci czeka na włączenie.
    expect(find.byType(TimeChart), findsNWidgets(3), reason: '2 + nałożone');
    expect(find.textContaining('Znalezione: 6 interwałów'), findsOneWidget);
    expect(find.text('Interwały nałożone na siebie'), findsOneWidget);
  });

  testWidgets('wykresy włącza się i wyłącza, ale jeden zawsze zostaje', (
    tester,
  ) async {
    final tool = await RecordingTool.showing(tester, run);
    await tool.tap(find.widgetWithText(FilterChip, 'Kadencja'));
    expect(find.byType(TimeChart), findsNWidgets(4));
    for (final name in ['Kadencja', 'Tempo']) {
      await tool.tap(find.widgetWithText(FilterChip, name));
    }
    expect(find.byType(TimeChart), findsNWidgets(2));
    final last = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Tętno'),
    );
    expect(last.onSelected, isNull);
  });

  testWidgets('wskazanie chwili widać na wszystkich wykresach', (tester) async {
    await RecordingTool.showing(tester, run);
    final chart = tester.getRect(find.byType(TimeChart).first);
    await tester.tapAt(chart.center);
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'^2\d:\d\d · ')), findsNWidgets(2));
  });

  testWidgets('wskazana chwila podaje tętno także przy innym kanale', (
    tester,
  ) async {
    final tool = await RecordingTool.showing(tester, run);
    // Zostaje sama kadencja, jak na zrzucie z uwagą autora.
    await tool.tap(find.widgetWithText(FilterChip, 'Kadencja'));
    await tool.tap(find.widgetWithText(FilterChip, 'Tętno'));
    await tool.tap(find.widgetWithText(FilterChip, 'Tempo'));
    expect(find.byIcon(Icons.favorite_rounded), findsNothing);

    final chart = tester.getRect(find.byType(TimeChart).first);
    await tester.tapAt(chart.center);
    await tester.pumpAndSettle();
    final header = tester
        .widget<Text>(find.textContaining(RegExp(r'^\d+:\d\d · .*kroków')))
        .data!;
    final [minutes, seconds] = header.split(' · ').first.split(':');
    final moment = int.parse(minutes) * 60 + int.parse(seconds);
    final beats = run.valuesOf(Channel.heartRate)[moment].round();
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Text && widget.semanticsLabel == 'tętno $beats',
      ),
      findsOneWidget,
    );
  });

  group('tabela interwałów', () {
    testWidgets('pokazuje pracę, tętno i średnie', (tester) async {
      final tool = await RecordingTool.showing(tester, run);
      // Raz w interwałach, raz w częściach treningu.
      expect(find.text('min/km'), findsNWidgets(2));
      // Trzy minuty to mniej niż kilometr.
      expect(find.text('m'), findsOneWidget);
      expect(find.text('Śr.'), findsNWidgets(2));
      expect(find.text('3:00'), findsWidgets);
      await tool.tapText('Tętno');
      expect(find.text('Do 90%'), findsOneWidget);
      expect(find.text('≥90%'), findsOneWidget);
      await tool.tap(find.text('Przerwy').first);
      for (final title in ['Po 60 s', 'Po 2 min']) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('Oddech'), findsNothing, reason: 'bez pasa');
    });

    testWidgets(
      'w średniej czas liczy się zwyczajnie, a praca i tętno z całego '
      'wysiłku',
      (tester) async {
        final analysis = RecordingAnalysis(
          recording: pyramid(),
          split: WorkoutSplit(pyramidWork),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: SingleChildScrollView(
              child: IntervalNumbersCard(analysis, onSelected: (_) {}),
            ),
          ),
        );
        List<String>? summary() =>
            tester.widget<IntervalTable>(find.byType(IntervalTable)).summary;
        // 300, 480 i 840 m w 1, 2 i 4 min: 1620 m w 7 min.
        expect(summary(), ['Śr.', '2:20', '540', '4:19']);
        await tester.tap(find.text('Tętno'));
        await tester.pumpAndSettle();
        expect(summary()!.take(2), ['Śr.', '174']);
      },
    );

    testWidgets('z pasem na klatce ma też oddechy', (tester) async {
      final tool = await RecordingTool.showing(
        tester,
        run.withChannel(Channel.breathing, [
          for (var second = 0; second < run.seconds; second++)
            20 + second / 200,
        ]),
      );
      await tool.tapText('Oddech');
      expect(find.textContaining('Oddechy na minutę'), findsOneWidget);
      expect(find.text('Oddechy pod koniec'), findsOneWidget);
    });

    testWidgets('pierwszy i ostatni interwał są obok siebie', (tester) async {
      await RecordingTool.showing(tester, run);
      expect(find.text('Od pierwszego do ostatniego'), findsOneWidget);
      for (final label in [
        'Tempo (/km)',
        'Tętno pod koniec',
        'Czas do 90% maks.',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('dotknięty wiersz zaznacza interwał na wykresie', (
      tester,
    ) async {
      final tool = await RecordingTool.showing(tester, run);
      await tool.tap(
        find.descendant(of: find.byType(InkWell), matching: find.text('2')),
      );
      expect(
        find.textContaining(RegExp(r'^Interwał 2 · 1[56]:\d\d–2[12]:\d\d$')),
        findsOneWidget,
      );
      await tool.tapText('Usuń interwał');
      expect(find.textContaining('ręcznie: 5 interwałów'), findsOneWidget);
      await tool.tapText('Wykryj od nowa');
      expect(find.textContaining('Znalezione: 6'), findsOneWidget);
    });
  });

  testWidgets('zaznaczony fragment da się dodać i przybliżyć', (tester) async {
    final tool = await RecordingTool.showing(tester, run);
    await tool.dragOnChart(from: 0.2, to: 0.28);
    expect(find.textContaining('Zaznaczenie · '), findsOneWidget);
    await tool.tapText('Dodaj interwał');
    expect(find.textContaining('ręcznie: 7 interwałów'), findsOneWidget);

    await tool.dragOnChart(from: 0.4, to: 0.8);
    await tool.tapText('Przybliż');
    final chart = tester.widget<TimeChart>(find.byType(TimeChart).first);
    expect(chart.window.from, greaterThan(const Duration(minutes: 5)));
    await tool.tapText('Cały wykres');
    expect(
      tester.widget<TimeChart>(find.byType(TimeChart).first).window,
      run.whole,
    );
  });

  group('narzucony schemat', () {
    testWidgets('trafia w swoje miejsce i daje się przesunąć', (tester) async {
      final tool = await RecordingTool.showing(tester, run);
      await tool.buildScheme(intervals: '6', work: '3', rest: '3');
      expect(find.textContaining('6 z 6, pierwszy od 10:00.'), findsOneWidget);
      await tool.tap(find.byTooltip('Przesuń o 5 s później'));
      expect(find.textContaining('6 z 6, pierwszy od 10:05.'), findsOneWidget);
      expect(find.textContaining('słabo pasuje'), findsNothing);
    });

    testWidgets('mówi, gdy nie pasuje', (tester) async {
      final tool = await RecordingTool.showing(tester, run);
      await tool.buildScheme(intervals: '5', work: '6', rest: '1');
      expect(find.textContaining('słabo pasuje'), findsOneWidget);
    });

    testWidgets('pusty nie przejdzie, a za długi zostaje do poprawki', (
      tester,
    ) async {
      final tool = await RecordingTool.showing(tester, run);
      await tool.tapText('Schemat');
      await tool.tapText('Ułóż własny');
      await tool.tapText('Dopasuj do wykresu');
      expect(find.text('Dodaj co najmniej jeden wysiłek.'), findsOneWidget);
      await tool.tap(find.byTooltip('Zamknij bez zapisu'));

      await tool.buildScheme(intervals: '2', work: '60', rest: '5');
      expect(find.textContaining('krótszy niż pierwszy'), findsOneWidget);
      await tool.tapText('Zmień');
      expect(tester.textIn('Wysiłek: długość'), '60');
      await tester.enterCell('Wysiłek: długość', '3');
      await tool.tap(find.byTooltip('Zamknij bez zapisu'));
      await tool.tapText('Wróć do edycji');
      await tool.tapText('Dopasuj do wykresu');
      expect(find.textContaining('krótszy niż pierwszy'), findsNothing);
      expect(find.textContaining('2 z 2'), findsOneWidget);
      expect(
        find.text(keepUnits('2 × 3 min, przerwa 5 min Z1')),
        findsOneWidget,
      );
    });

    testWidgets('po nieudanym zostaje dotychczasowy podział', (tester) async {
      final tool = await RecordingTool.showing(tester, run);
      await tool.buildScheme(intervals: '2', work: '60', rest: '5');
      expect(find.textContaining('Interwały nałożone'), findsOneWidget);
    });

    testWidgets('bez podziału zostaje jeden wysiłek', (tester) async {
      final tool = await RecordingTool.showing(tester, run);
      await tool.tapText('Bez podziału');
      expect(find.text('Interwały nałożone na siebie'), findsNothing);
      expect(find.textContaining('jeden ciągły wysiłek'), findsOneWidget);
      expect(find.text('Średnio w wysiłku'), findsOneWidget);
      // Nie ma czego pominąć, więc to średnia z całości.
      expect(find.textContaining('z całego treningu'), findsOneWidget);
      expect(find.textContaining('bez rozgrzewki'), findsNothing);
    });
  });

  testWidgets('szukać można po jednym kanale', (tester) async {
    final tool = await RecordingTool.showing(tester, run);
    await tool.tap(find.widgetWithText(ChoiceChip, 'Tętno'));
    expect(find.textContaining('Znalezione: 6'), findsOneWidget);
  });

  group('strefy', () {
    testWidgets('są z zegarka, bo plik może być cudzy', (tester) async {
      final tool = await RecordingTool.showing(
        tester,
        run,
        settings: const AppSettings().withHeartRateZones(
          HeartRateZones.fromMax(180),
        ),
      );
      await tool.tapText('Wskaźniki');
      expect(find.text('Strefy z zegarka, maks. 195'), findsOneWidget);
      await tool.tapText('Zmień strefy');
      await tool.tapText('Moje strefy');
      expect(find.text('Moje strefy, maks. 180'), findsOneWidget);
    });

    testWidgets('mówią, gdy zegarek liczy je od progu', (tester) async {
      await RecordingTool.showing(
        tester,
        recordingOf(
          const [(1500, 0.7)],
          zones: HeartRateZones(200, const [
            120,
            150,
            160,
            170,
            180,
          ], threshold: 180),
        ),
      );
      expect(
        find.textContaining('od progu mleczanowego: 180, czyli 90%'),
        findsOneWidget,
      );
    });

    testWidgets('własne, gdy tętno maksymalne jest to samo', (tester) async {
      final tool = await RecordingTool.showing(
        tester,
        run,
        settings: const AppSettings().withHeartRateZones(
          HeartRateZones(195, const [90, 120, 140, 160, 180]),
        ),
      );
      await tool.tapText('Wskaźniki');
      expect(find.text('Moje strefy, maks. 195'), findsOneWidget);
    });

    testWidgets('da się wpisać inne, tylko do tego pliku', (tester) async {
      final tool = await RecordingTool.showing(tester, run);
      await tool.tapText('Wskaźniki');
      await tool.tapText('Zmień strefy');
      await tool.tapText('Wpisz inne…');
      await tester.enterText(
        find.descendant(
          of: find.byType(NumberField).first,
          matching: find.byType(TextField),
        ),
        '201',
      );
      await tester.pumpAndSettle();
      await tool.tapText('Zapisz');
      expect(find.text('Wpisane strefy, maks. 201'), findsOneWidget);
    });
  });

  testWidgets('zły plik daje komunikat i nie zamyka narzędzia', (tester) async {
    final tool = RecordingTool(tester);
    await tool.open();
    await tool.choose(Uint8List.fromList(List.filled(40, 7)));
    expect(find.textContaining('To nie jest plik .fit'), findsOneWidget);
    await tool.choose(fitFileOf(run));
    expect(find.text('Bieg'), findsOneWidget);
    await tool.choose(Uint8List.fromList(List.filled(40, 7)));
    expect(find.textContaining('To nie jest plik .fit'), findsOneWidget);
    expect(find.text('Bieg'), findsOneWidget, reason: 'poprzedni zostaje');
  });

  testWidgets('z pliku z kilkoma treningami wybiera się jeden', (tester) async {
    final bike = recordingOf(const [(900, 0.6)], activity: Activity.cycling);
    final after = recordingOf(const [
      (600, 0.7),
    ], start: bike.end.add(const Duration(minutes: 1)));
    final tool = RecordingTool(tester);
    await tool.open();
    await tool.choose(fitFileWith([bike, after]));
    expect(find.text('Rower · 15:00'), findsOneWidget);
    await tool.tapText('Bieg · 10:00');
    expect(find.textContaining('· 10:00'), findsOneWidget);
  });

  testWidgets('samo tętno też wystarcza', (tester) async {
    final tool = RecordingTool(tester);
    await tool.open();
    await tool.choose(
      fitFileOf(
        recordingOf(
          [(600, 0.5), ...intervalsOf(4, 240, rest: 180), (420, 0.4)],
          activity: Activity.other,
          channels: const {Channel.heartRate},
        ),
      ),
    );
    expect(find.text('Trening'), findsOneWidget);
    expect(find.textContaining('Znalezione: 4'), findsOneWidget);
    expect(find.byType(FilterChip), findsNothing);
  });

  testWidgets('zapis bez tętna też da się obejrzeć', (tester) async {
    final tool = RecordingTool(tester);
    await tool.open();
    await tool.choose(
      fitFileOf(
        recordingOf(
          const [(1200, 0.6)],
          activity: Activity.cycling,
          channels: const {Channel.power, Channel.speed},
        ),
      ),
    );
    expect(find.text('Rower'), findsOneWidget);
    expect(find.text('Prędkość'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('duża czcionka i angielski się mieszczą', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final tool = await RecordingTool.showing(tester, run);
    expect(tester.takeException(), isNull);
    await tool.tapText('Wskaźniki');
    expect(tester.takeException(), isNull);
  });

  test('zapis z plików testowych jest taki, jak zakładają testy', () {
    expect(run.length, const Duration(minutes: 50));
    expect(run.has(Channel.cadence), isTrue);
    expect(Recording.isDate(run.start), isTrue);
  });
}
