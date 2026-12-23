import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/time_range.dart';
import 'package:planer_treningow/ui/widgets/time_chart.dart';

import '../recordings.dart';
import 'recording_tool.dart';

/// 4 × 4 min po rozgrzewce trwającej [warmUp] sekund.
Recording _workout({required int month, int warmUp = 400}) => recordingOf(
  [(warmUp, 0.5), ...intervalsOf(4, 240, rest: 180), (300, 0.4)],
  start: DateTime.utc(2026, month, 20, 16),
  zones: HeartRateZones.fromMax(195),
);

void main() {
  final june = _workout(month: 6);
  final july = _workout(month: 7, warmUp: 600);

  TimeChart firstChart(WidgetTester tester) =>
      tester.widget<TimeChart>(find.byType(TimeChart).first);

  Future<RecordingTool> compare(
    WidgetTester tester,
    Recording first,
    Recording second,
  ) async {
    final tool = await RecordingTool.showing(tester, first);
    tool.files.toOpen = fitFileOf(second);
    await tool.tapText('Porównaj');
    return tool;
  }

  testWidgets('kładzie oba treningi na jednym wykresie', (tester) async {
    // Nowszy otwarty jako pierwszy i tak jest w tabeli drugi.
    await compare(tester, july, june);
    expect(find.text('Porównanie'), findsOneWidget);
    expect(firstChart(tester).lines, hasLength(2));
    expect(find.textContaining('20 cze · '), findsOneWidget);
    expect(find.textContaining('20 lip · '), findsOneWidget);
    for (final title in [
      'Interwał po interwale',
      'Tętno w częściach treningu',
      'W interwałach',
      'Cały trening',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    final header = find.text('20 cze').first;
    expect(
      tester.getCenter(header).dx,
      lessThan(tester.getCenter(find.text('20 lip').first).dx),
    );
    // Ta sama praca, więc i wniosek jest prosty.
    expect(find.textContaining('Wydajność podobna'), findsOneWidget);
  });

  testWidgets('wyrównuje do pierwszego interwału albo do startu', (
    tester,
  ) async {
    final tool = await compare(tester, june, july);
    // Czerwcowy ma o 200 s krótszą rozgrzewkę.
    final before = firstChart(tester).lines.first.values;
    expect(before.indexWhere((value) => !value.isNaN), closeTo(200, 5));
    await tool.tapText('Od startu');
    expect(firstChart(tester).lines.first.values.first.isNaN, isFalse);
  });

  testWidgets('zaznacza interwał z tabeli i przybliża', (tester) async {
    final tool = await compare(tester, june, july);
    await tool.tap(
      find.descendant(of: find.byType(InkWell), matching: find.text('2')),
    );
    final selection = firstChart(tester).selection!;
    expect(selection.length.inSeconds, closeTo(240, 10));
    await tool.tapText('Przybliż');
    expect(firstChart(tester).window, selection);
    await tool.tapText('Cały wykres');
    expect(firstChart(tester).window.to, july.length);
  });

  testWidgets('różne dyscypliny porównuje tylko po tętnie', (tester) async {
    final ride = recordingOf(
      const [(1800, 0.6)],
      activity: Activity.cycling,
      channels: const {Channel.heartRate, Channel.speed, Channel.power},
    );
    await compare(tester, june, ride);
    expect(find.textContaining('To różne dyscypliny'), findsOneWidget);
    expect(find.text('Bieg · Rower'), findsOneWidget);
    expect(find.byType(FilterChip), findsNothing);
  });

  testWidgets('zły drugi plik zostawia pierwszy z komunikatem', (tester) async {
    final tool = await RecordingTool.showing(tester, june);
    tool.files.toOpen = Uint8List.fromList(List.filled(40, 7));
    await tool.tapText('Porównaj');
    expect(find.textContaining('To nie jest plik .fit'), findsOneWidget);
    expect(find.text('Bieg'), findsOneWidget);
    expect(find.text('Porównanie'), findsNothing);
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
    tool.files.toOpen = fitFileOf(july);
    await tool.tapText('Compare');
    tool.expectEnglish();
  });
}
