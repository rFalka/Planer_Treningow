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
import 'package:planer_treningow/ui/widgets/large_title_bar.dart';
import 'package:planer_treningow/ui/widgets/numbers_table.dart';
import 'package:planer_treningow/ui/widgets/progress_chart.dart';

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

  /// Liczby z wiersza tabeli o podpisie [label].
  List<String> cellsOf(WidgetTester tester, String label) => [
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: find.ancestor(of: find.text(label), matching: find.byType(Row)),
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
    expect(find.text('Seria: 4 treningi'), findsOneWidget);
    // Inny plik nie dziedziczy serii po poprzednim.
    tool.files.allToOpen = [fitFileOf(june.first)];
    await tool.tap(find.byTooltip('Wybierz inny plik'));
    expect(find.textContaining('01.06.2026'), findsOneWidget);
    expect(find.textContaining('Seria:'), findsNothing);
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

    await tool.tapText('Od 90% maks. w interwałach');
    // Do 180 dochodzi tylko pierwszy: cztery interwały po ok. 4 min.
    final [first, ...rest] = [for (final point in chart().points) point.value];
    expect(first, closeTo(15.5, 0.6));
    expect(rest, [0, 0, 0]);
    expect(find.text('Od 90% maks. w interwałach'), findsNWidgets(2));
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
    expect(find.text('4 cze *'), findsOneWidget);
    expect(find.text('8 cze'), findsOneWidget);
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
      await tool.tapText('Seria: 4 treningi');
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
    expect(find.text('Za mało treningów'), findsOneWidget);
    expect(find.text('Od początku do końca'), findsNothing);
    // Same liczby i tak się przydają.
    expect(cellsOf(tester, '1 cze').skip(1), ['180', '180']);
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
  });
}
