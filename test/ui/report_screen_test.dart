import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/ui/recording/report_card.dart';
import 'package:planer_treningow/ui/widgets/time_chart.dart';

import '../recordings.dart';
import 'recording_tool.dart';

void main() {
  final june = recordingOf(
    [(400, 0.5), ...intervalsOf(4, 240, rest: 180), (300, 0.4)],
    start: DateTime.utc(2026, 6, 20, 16),
    zones: HeartRateZones.fromMax(195),
  );

  Future<RecordingTool> openReport(WidgetTester tester) async {
    final tool = await RecordingTool.showing(tester, june);
    await tool.tapText('Raport');
    return tool;
  }

  /// Rysowanie obrazu czeka na prawdziwy czas, a nie ten z testu.
  Future<void> tapAndDraw(RecordingTool tool, String text) async {
    await tool.tester.runAsync(() async {
      await tool.tester.tap(find.text(text));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tool.tester.pumpAndSettle();
  }

  testWidgets('wysyła obraz z datą w nazwie', (tester) async {
    final tool = await openReport(tester);
    expect(find.byType(ReportCard), findsOneWidget);
    await tapAndDraw(tool, 'Wyślij obraz…');
    expect(tool.files.sentName, 'trening-2026-06-20.png');
    final png = tool.files.sentImage!;
    expect(png.sublist(1, 4), 'PNG'.codeUnits);
    // Szerokość z nagłówka pliku: karta w potrójnej gęstości.
    expect(ByteData.sublistView(png).getUint32(16), ReportCard.width * 3);
  });

  testWidgets('na komputerze zapisuje obraz na dysku', (tester) async {
    final tool = await RecordingTool.showing(tester, june);
    tool.files.canSend = false;
    await tool.tapText('Raport');
    await tapAndDraw(tool, 'Zapisz obraz');
    expect(tool.files.sentImage, isNotNull);
    expect(find.text('Obraz jest zapisany.'), findsOneWidget);
  });

  testWidgets('wiadomość ma komentarz i da się ją skopiować i wysłać', (
    tester,
  ) async {
    final tool = await openReport(tester);
    await tester.enterText(find.byType(TextField), 'Dobra robota!');
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(ReportCard),
        matching: find.text('Dobra robota!'),
      ),
      findsOneWidget,
    );
    await tool.tapText('Wiadomość');
    expect(find.byType(ReportCard), findsNothing);
    expect(find.widgetWithText(FilterChip, 'Wykres'), findsNothing);
    expect(find.widgetWithText(FilterChip, 'Strefy'), findsOneWidget);
    await tool.tapText('Kopiuj wiadomość');
    expect(tool.sharing.clipboard, contains('\n\nDobra robota!\n\n'));
    expect(tool.sharing.clipboard, contains('Interwały (4)'));
    await tool.tapText('Wyślij…');
    expect(tool.sharing.sent, tool.sharing.clipboard);
  });

  testWidgets('części da się wyłączyć', (tester) async {
    final tool = await openReport(tester);
    Finder inCard(String text) =>
        find.descendant(of: find.byType(ReportCard), matching: find.text(text));
    expect(inCard('TRIMP'), findsOneWidget);
    await tool.tap(find.widgetWithText(FilterChip, 'Tętno'));
    expect(inCard('TRIMP'), findsNothing);
    await tool.tap(find.widgetWithText(FilterChip, 'Wykres'));
    expect(find.byType(TimeChart), findsNothing);
    await tool.tap(find.widgetWithText(FilterChip, 'Interwały'));
    await tool.tap(find.widgetWithText(FilterChip, 'Strefy'));
    expect(inCard('Z5'), findsNothing);
    expect(inCard('Czas'), findsOneWidget);
  });

  testWidgets('po angielsku i dużą czcionką wszystko się mieści', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => currentLanguage = Language.polish);
    final tool = await RecordingTool.showing(
      tester,
      june,
      settings: const AppSettings(language: Language.english),
    );
    await tool.tapText('Report');
    tool.expectEnglish();
    await tool.tapText('Message');
    tool.expectEnglish();
  });
}
