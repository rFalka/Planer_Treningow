import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/ui/recording/heart_rate_overlay_chart.dart';
import 'package:planer_treningow/ui/recording/report_card.dart';
import 'package:planer_treningow/ui/widgets/large_title_bar.dart';
import 'package:planer_treningow/ui/widgets/numbers_table.dart';
import 'package:planer_treningow/ui/widgets/progress_chart.dart';
import 'package:planer_treningow/ui/widgets/time_chart.dart';

import '../recordings.dart';
import 'recording_tool.dart';

/// Interwały 4 × 4 min zrobione [day] dni po 1 czerwca, zawsze w tym samym
/// tempie.
Recording _workout(int day, double beats, {int count = 4}) => evenIntervals(
  start: DateTime.utc(2026, 6, 1 + day, 16),
  work: 4,
  beats: beats,
  count: count,
  zones: HeartRateZones.fromMax(200),
);

Uint8List _zipOf(List<Recording> recordings) {
  final archive = Archive();
  for (final (index, recording) in recordings.indexed) {
    archive.addFile(ArchiveFile.bytes('$index.fit', fitFileOf(recording)));
  }
  return ZipEncoder().encodeBytes(archive);
}

void main() {
  final june = [
    for (final (index, beats) in const [180.0, 176.0, 172.0, 168.0].indexed)
      _workout(index * 7, beats),
  ];

  /// Podpis w tabeli, a nie w legendzie wykresu.
  Finder labelOf(String label) => find.descendant(
    of: find.byType(NumbersTable),
    matching: find.text(label),
  );

  /// Liczby z wiersza tabeli o podpisie [label].
  List<String> cellsOf(WidgetTester tester, String label) => [
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: find.ancestor(of: labelOf(label), matching: find.byType(Row)),
        matching: find.byType(Text),
      ),
    ))
      if (text.data != label) text.data!,
  ];

  Future<RecordingTool> open(
    WidgetTester tester,
    List<Recording> recordings, {
    AppSettings settings = const AppSettings(),
  }) async {
    final tool = RecordingTool(tester);
    await tool.open(settings: settings);
    tool.files.allToOpen = [for (final one in recordings) fitFileOf(one)];
    await tool.tapText(tr('Wybierz plik .fit', 'Choose a .fit file'));
    return tool;
  }

  testWidgets('z kilku plików wychodzi seria z wnioskiem', (tester) async {
    final tool = await open(tester, june);
    expect(find.text('Wybierz treningi'), findsOneWidget);
    expect(find.text('4 treningi'), findsOneWidget);
    // Nic nie jest zaznaczone, bo nie wiadomo, co z czym porównać.
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Otwórz'))
          .onPressed,
      isNull,
    );
    await tool.tapText('Zaznacz wszystkie');
    await tool.tapText('Porównaj (4)');

    expect(find.text('Seria treningów'), findsOneWidget);
    expect(find.text('Bieg · 4 treningi · 1 cze – 22 cze'), findsOneWidget);
    expect(find.text('Przy tej samej pracy tętno spadło o 12'), findsOneWidget);
    expect(cellsOf(tester, 'Tętno pod koniec interwałów'), [
      '180',
      '168',
      '−12',
    ]);
    expect(cellsOf(tester, 'Tempo').last, '0:00');
    // Pogrubiona jest tylko zmiana większa niż zwykłe wahania.
    FontWeight? weightOf(String text) =>
        tester.widget<Text>(find.text(text).first).style?.fontWeight;
    expect(weightOf('−12'), FontWeight.w600);
    expect(weightOf('0:00'), isNot(FontWeight.w600));
    // Treningi mają obok tempa tętno zmierzone i przeliczone.
    expect(cellsOf(tester, '1 cze').skip(1), ['180', '180']);
    expect(cellsOf(tester, '22 cze').skip(1), ['168', '168']);

    // Pod spodem jest otwarty najnowszy trening.
    await tool.tap(find.byType(CircleBackButton));
    expect(find.textContaining('22.06.2026'), findsOneWidget);
    expect(find.text('Seria treningów'), findsOneWidget);
    // Inny plik nie dziedziczy serii po poprzednim.
    tool.files.allToOpen = [fitFileOf(june.first)];
    await tool.tap(find.byTooltip('Wybierz inny plik'));
    expect(find.textContaining('01.06.2026'), findsOneWidget);
    expect(find.text('Seria treningów'), findsNothing);
  });

  testWidgets('dotknięty wskaźnik trafia na wykres', (tester) async {
    final tool = await open(tester, june);
    await tool.tapText('Zaznacz wszystkie');
    await tool.tapText('Porównaj (4)');
    ProgressChart chart() => tester.widget(find.byType(ProgressChart));
    expect(
      [for (final point in chart().points) point.value.round()],
      [180, 176, 172, 168],
    );
    expect(chart().ranges, hasLength(4));
    // Pasmo zwykłych wahań to co najmniej 3 uderzenia w obie strony.
    for (final (:low, :high) in chart().ranges!) {
      expect(high - low, greaterThanOrEqualTo(6));
    }

    await tool.tapText('Od 90% maks. w interwałach');
    // Do 180 dochodzi tylko pierwszy: cztery interwały po ok. 4 min.
    final [first, ...rest] = [for (final point in chart().points) point.value];
    expect(first, closeTo(15.5, 0.6));
    expect(rest, [0, 0, 0]);
    expect(find.text('Od 90% maks. w interwałach'), findsNWidgets(2));
  });

  group('tętno na jednej osi', () {
    TimeChart chart(WidgetTester tester) =>
        tester.widget(find.byType(TimeChart));

    /// Pozycja w legendzie, od lewej do prawej: nazwa i tętno.
    List<String> legend(WidgetTester tester) => [
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find.descendant(
            of: find.byType(HeartRateOverlayChart),
            matching: find.byType(InkWell),
          ),
          matching: find.byType(Text),
        ),
      ))
        text.data!,
    ];

    Finder entry(String date) => find.descendant(
      of: find.byType(HeartRateOverlayChart),
      matching: find.text(date),
    );

    testWidgets('ma linię z każdego treningu, coraz mocniejszą', (
      tester,
    ) async {
      final tool = await open(tester, june);
      await tool.tapText('Zaznacz wszystkie');
      await tool.tapText('Porównaj (4)');
      expect(legend(tester), [
        for (final (date, beats) in const [
          ('1 cze', '180'),
          ('8 cze', '176'),
          ('15 cze', '172'),
          ('22 cze', '168'),
        ]) ...[date, beats],
      ]);
      // Na telefonie mieszczą się trzy treningi obok siebie.
      double top(String date) => tester.getTopLeft(entry(date)).dy;
      expect(top('15 cze'), top('1 cze'));
      expect(top('22 cze'), greaterThan(top('1 cze')));
      expect(chart(tester).bands, hasLength(4));
      final lines = chart(tester).lines;
      expect(
        [for (final line in lines) line.values.first.round()],
        [180, 176, 172, 168],
      );
      // Na jasnym tle mocniejszy znaczy ciemniejszy.
      for (var index = 1; index < lines.length; index++) {
        expect(
          lines[index].color.computeLuminance(),
          lessThan(lines[index - 1].color.computeLuminance()),
        );
      }
    });

    testWidgets('wskazana chwila pokazuje w legendzie tętno z niej', (
      tester,
    ) async {
      final tool = await open(tester, june);
      await tool.tapText('Zaznacz wszystkie');
      await tool.tapText('Porównaj (4)');
      // W połowie pierwszej przerwy tętno jest o 40 niższe.
      chart(tester).onPointed!(const Duration(seconds: 330));
      await tester.pump();
      expect(find.text('5:30'), findsOneWidget);
      expect(legend(tester).where((text) => text.length == 3), [
        '140',
        '136',
        '132',
        '128',
      ]);

      await tool.tapText('Średni interwał');
      // Cztery minuty wysiłku i trzy przerwy. Program sam znajduje granice,
      // więc mogą się różnić o kilka sekund.
      expect(chart(tester).window.to.inSeconds, closeTo(420, 15));
      expect(chart(tester).bands.single.to.inSeconds, closeTo(240, 15));
      // Po zmianie widoku nic nie jest wskazane.
      expect(legend(tester), contains('180'));
      chart(tester).onPointed!(const Duration(seconds: 330));
      await tester.pump();
      expect(find.text('5:30 od początku interwału'), findsOneWidget);
      expect(legend(tester), contains('140'));
    });

    testWidgets('dotknięte treningi zostają w kolorze, reszta szarzeje', (
      tester,
    ) async {
      final tool = await open(tester, june);
      await tool.tapText('Zaznacz wszystkie');
      await tool.tapText('Porównaj (4)');
      final before = chart(tester).lines;
      await tool.tap(entry('1 cze'));
      await tool.tap(entry('22 cze'));
      final after = chart(tester).lines;
      // Wyróżnione są na wierzchu i nie zmieniają koloru.
      expect(after[2].color, before.first.color);
      expect(after[3].color, before.last.color);
      expect(after[2].values, before.first.values);
      expect(after[0].color, after[1].color);
      expect(after[0].width, lessThan(after[2].width));

      await tool.tap(entry('1 cze'));
      await tool.tap(entry('22 cze'));
      expect(
        [for (final line in chart(tester).lines) line.color],
        [for (final line in before) line.color],
      );
    });

    testWidgets('raport ma to samo co ekran', (tester) async {
      final tool = await open(tester, june);
      await tool.tapText('Zaznacz wszystkie');
      await tool.tapText('Porównaj (4)');
      await tool.tapText('Tempo');
      await tool.tapText('Raport z serii');
      Finder inCard(String text) => find.descendant(
        of: find.byType(ReportCard),
        matching: find.text(text),
      );
      expect(inCard('1 cze – 22 cze 2026'), findsOneWidget);
      // Wniosek jest z wybranego wskaźnika.
      expect(inCard('Bez wyraźnej zmiany'), findsOneWidget);
      // W tabeli pogrubiona jest tylko wyraźna zmiana.
      List<(String, FontWeight?)> row(String label) => [
        for (final text in tester.widgetList<Text>(
          find.descendant(
            of: find.ancestor(of: inCard(label), matching: find.byType(Row)),
            matching: find.byType(Text),
          ),
        ))
          (text.data!, text.style?.fontWeight),
      ];
      final beats = row('Tętno przy tej samej pracy');
      expect(
        [for (final (text, _) in beats) text],
        ['Tętno przy tej samej pracy', '180', '168', '−12'],
      );
      expect(beats.last.$2, FontWeight.w700);
      expect(beats[1].$2, isNot(FontWeight.w700));
      expect(row('Tempo').last.$2, isNot(FontWeight.w700));
      expect(inCard('Tętno: cały trening'), findsOneWidget);
      expect(inCard('Tętno: średni interwał'), findsOneWidget);
      expect(find.byType(TimeChart), findsNWidgets(2));
      // Oba wykresy objaśnia jedna legenda, nad pierwszym z nich.
      List<OverlayLegend> legends() => [
        for (final chart in tester.widgetList<HeartRateOverlayChart>(
          find.byType(HeartRateOverlayChart),
        ))
          chart.legend,
      ];
      expect(legends(), [OverlayLegend.compact, OverlayLegend.hidden]);
      // Data stoi w legendzie i w tabeli.
      expect(inCard('8 cze'), findsNWidgets(2));
      await tool.tap(find.widgetWithText(FilterChip, 'Tętno'));
      expect(inCard('Tętno: cały trening'), findsNothing);
      expect(legends(), [OverlayLegend.compact]);

      await tool.tapText('Wiadomość');
      // Na wykresy wiadomość nie ma miejsca.
      expect(find.widgetWithText(FilterChip, 'Średni interwał'), findsNothing);
      await tool.tapText('Kopiuj wiadomość');
      expect(tool.sharing.clipboard, startsWith('Bieg, 1 cze – 22 cze 2026'));

      await tool.tapText('Obraz');
      await tester.runAsync(() async {
        await tester.tap(find.text('Wyślij obraz…'));
        await Future<void>.delayed(const Duration(milliseconds: 800));
      });
      await tester.pumpAndSettle();
      expect(tool.files.sentName, 'seria-2026-06-01-2026-06-22.png');
      expect(tool.files.sentImage, isNotNull);
    });
  });

  testWidgets('trening z serii otwiera się obok bieżącego', (tester) async {
    final tool = await open(tester, june);
    await tool.tapText('Zaznacz wszystkie');
    await tool.tapText('Porównaj (4)');
    Finder rowOf(String date) => find.descendant(
      of: find.byType(NumbersTable).last,
      matching: find.text(date),
    );
    // Otwartego nie ma z czym porównać.
    await tool.tap(rowOf('22 cze'));
    expect(find.text('Porównanie'), findsNothing);
    await tool.tap(rowOf('8 cze'));
    expect(find.text('Porównanie'), findsOneWidget);
    expect(
      find.text('Przy tej samej pracy tętno było niższe o 8.'),
      findsOneWidget,
    );
  });

  testWidgets('na schodach jest też szacowany VO2max', (tester) async {
    final tool = await open(tester, [
      for (final (index, steps) in const [96.0, 100.0, 104.0, 108.0].indexed)
        evenIntervals(
          start: DateTime.utc(2026, 6, 1 + index * 7, 16),
          work: steps,
          beats: 180,
          channel: Channel.cadence,
          activity: Activity.stairs,
          zones: HeartRateZones.fromMax(200),
        ),
    ]);
    await tool.tapText('Zaznacz wszystkie');
    await tool.tapText('Porównaj (4)');
    await tool.tapText('Szacowany VO2max');
    // 21,6 zamiast 19,2 m w górę na minutę przy tym samym tętnie.
    expect(find.textContaining('Szacowany VO2max wyższy o '), findsOneWidget);

    await tool.tap(find.byType(CircleBackButton));
    await tool.tapText('Wskaźniki');
    expect(find.text('Szacowany VO2max'), findsOneWidget);
    expect(
      find.textContaining(
        RegExp(
          r'^Z 4 interwałów: 2[01],\d m w górę na minutę przy 90% tętna '
          r'maksymalnego\.$',
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('trening z niepewnym tętnem ma gwiazdkę', (tester) async {
    final gappy = _workout(3, 178);
    final tool = await open(tester, [
      ...june,
      gappy.withChannel(Channel.heartRate, [
        for (final (second, beats) in gappy.valuesOf(Channel.heartRate).indexed)
          second % 100 < 40 ? Recording.missing : beats,
      ]),
    ]);
    await tool.tapText('Zaznacz wszystkie');
    await tool.tapText('Porównaj (5)');
    expect(labelOf('4 cze *'), findsOneWidget);
    expect(labelOf('8 cze'), findsOneWidget);
    expect(find.textContaining('z gwiazdką'), findsOneWidget);
  });

  group('do otwartego treningu', () {
    testWidgets('zaznacza podobne z archiwum, bez niego samego', (
      tester,
    ) async {
      final tool = await RecordingTool.showing(tester, june.last);
      tool.files.allToOpen = [
        _zipOf([...june, _workout(30, 170, count: 8)]),
      ];
      await tool.tapText('Porównaj');
      // Cztery z archiwum, w tym jeden dwa razy dłuższy.
      expect(find.text('4 treningi'), findsOneWidget);
      expect(find.text('Porównaj (3)'), findsOneWidget);
      await tool.tapText('Porównaj (3)');
      expect(find.text('Bieg · 4 treningi · 1 cze – 22 cze'), findsOneWidget);
    });

    testWidgets('jeden wybrany daje zwykłe porównanie', (tester) async {
      final tool = await RecordingTool.showing(tester, june.last);
      tool.files.allToOpen = [_zipOf(june.sublist(0, 3))];
      await tool.tapText('Porównaj');
      await tool.tapText('Zaznacz wszystkie');
      await tool.tap(find.byType(CheckboxListTile).last);
      await tool.tapText('Porównaj (1)');
      expect(find.text('Porównanie'), findsOneWidget);
    });

    testWidgets('niepasujące odkłada z powodem', (tester) async {
      final tool = await RecordingTool.showing(tester, june.last);
      tool.files.allToOpen = [
        for (final other in [
          june[0],
          june[1],
          _workout(3, 170, count: 6),
          recordingOf(
            [(1680, 0.6)],
            activity: Activity.rowing,
            start: DateTime.utc(2026, 6, 5, 16),
          ),
        ])
          fitFileOf(other),
      ];
      await tool.tapText('Porównaj');
      await tool.tapText('Zaznacz wszystkie');
      await tool.tapText('Porównaj (4)');
      expect(find.text('Bieg · 3 treningi · 1 cze – 22 cze'), findsOneWidget);
      expect(find.text('Poza serią'), findsOneWidget);
      expect(find.text('Inna dyscyplina'), findsOneWidget);
      expect(find.textContaining('Inny układ interwałów'), findsOneWidget);
      expect(find.text('4\u00A0cze'), findsOneWidget);
      expect(find.text('5\u00A0cze'), findsOneWidget);
    });

    testWidgets('po zmianie schematu seria liczy się od nowa', (tester) async {
      final tool = await RecordingTool.showing(tester, june.last);
      tool.files.allToOpen = [_zipOf(june.sublist(0, 3))];
      await tool.tapText('Porównaj');
      await tool.tapText('Porównaj (3)');
      await tool.tap(find.byType(CircleBackButton));
      await tool.tapText('Schemat');
      await tool.tapText('Wybierz schemat');
      await tool.tapText('10 × 1 min');
      await tool.tapText('Seria treningów');
      // Ten schemat nie leży na czterominutowych interwałach.
      expect(find.text('Seria treningów'), findsOneWidget);
      expect(find.text('Tętno pod koniec interwałów'), findsWidgets);
    });
  });

  testWidgets('dwa treningi to za mało na kierunek zmian', (tester) async {
    final tool = await open(tester, [
      june.first,
      june.last,
      _workout(3, 170, count: 6),
    ]);
    await tool.tapText('Zaznacz wszystkie');
    await tool.tapText('Porównaj (3)');
    expect(find.text('Bieg · 2 treningi · 1 cze – 22 cze'), findsOneWidget);
    expect(find.text('Za mało treningów'), findsOneWidget);
    expect(find.text('Od początku do końca'), findsNothing);
    // Same liczby i tak się przydają.
    expect(cellsOf(tester, '1 cze').skip(1), ['180', '180']);
  });

  testWidgets('bez tętna nie ma wykresu ani raportu', (tester) async {
    final tool = await open(tester, [
      for (var day = 1; day < 4; day++)
        recordingOf(
          const [(1500, 0.6)],
          channels: const {Channel.speed},
          start: DateTime.utc(2026, 6, day, 16),
        ),
    ]);
    await tool.tapText('Zaznacz wszystkie');
    await tool.tapText('Porównaj (3)');
    expect(find.text('Bieg · 3 treningi · 1 cze – 3 cze'), findsOneWidget);
    expect(find.text('Tętno na jednej osi'), findsNothing);
    expect(find.text('Raport z serii'), findsNothing);
  });

  testWidgets('otwarty trening bez daty zostaje poza serią', (tester) async {
    final undated = evenIntervals(
      start: DateTime.utc(1990),
      work: 4,
      beats: 170,
      zones: HeartRateZones.fromMax(200),
    );
    final tool = await RecordingTool.showing(tester, undated);
    tool.files.allToOpen = [_zipOf(june.sublist(0, 3))];
    await tool.tapText('Porównaj');
    await tool.tapText('Porównaj (3)');
    expect(find.text('Bieg · 3 treningi · 1 cze – 15 cze'), findsOneWidget);
    expect(find.text('Nie wiadomo, z kiedy są'), findsOneWidget);
    // Porównać można go i tak, tylko bez kolejności.
    await tool.tap(
      find.descendant(
        of: find.byType(NumbersTable).last,
        matching: find.text('8 cze'),
      ),
    );
    expect(find.text('Porównanie'), findsOneWidget);
  });

  testWidgets('archiwum bez treningów daje komunikat', (tester) async {
    final tool = RecordingTool(tester);
    await tool.open();
    tool.files.allToOpen = [
      Uint8List.fromList([1, 2, 3]),
    ];
    await tool.tapText('Wybierz plik .fit');
    expect(find.textContaining('To nie jest plik .fit'), findsOneWidget);
  });

  testWidgets('po angielsku i dużą czcionką wszystko się mieści', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => currentLanguage = Language.polish);
    final tool = await open(tester, [
      ...june,
      _workout(3, 170, count: 6),
    ], settings: const AppSettings(language: Language.english));
    tool.expectEnglish();
    await tool.tapText('Select all');
    await tool.tapText('Compare (5)');
    expect(find.text('Workout series'), findsOneWidget);
    await tool.tapText('How we work it out');
    tool.expectEnglish();
    for (final metric in [
      'Pace',
      'Heart rate at the end of the intervals',
      'Drop after 60\u00A0s',
      'From 90% of max in the intervals',
      'Change during the workout',
      'TRIMP',
    ]) {
      await tool.tapText(metric);
      tool.expectEnglish();
    }
    await tool.tapText('Average interval');
    tool.expectEnglish();
    await tool.tapText('Series report');
    tool.expectEnglish();
    await tool.tapText('Message');
    tool.expectEnglish();
  });
}
