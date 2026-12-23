import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';

import '../recordings.dart';
import 'recording_tool.dart';

/// Dwie godziny równej pracy, w której tętno powoli rośnie od połowy.
final _steady = Recording(
  activity: Activity.stairs,
  start: DateTime.utc(2026, 11, 7, 9),
  channels: {
    Channel.cadence: List.filled(7200, 90),
    Channel.heartRate: [
      for (var second = 0; second < 7200; second++)
        second < 3000 ? 140 : 140 + (second - 3000) ~/ 300 * 1.0,
    ],
  },
);

/// Dwa podobne podejścia, z których drugie szło się wolniej.
final _hike = hikeOf(const [
  (600, 0, 1.2, 110),
  (1500, 150, 0.5, 150),
  (1500, -150, 0.8, 120),
  (900, 0, 0, null),
  (1900, 150, 0.4, 156),
  (1500, -150, 0.8, 122),
]);

void main() {
  testWidgets('długi równy wysiłek mówi, od kiedy kosztuje więcej', (
    tester,
  ) async {
    await RecordingTool.showing(tester, _steady);
    expect(find.text('2:00:00'), findsWidgets);
    expect(find.text('Koszt tej samej pracy'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'^Od 8\d:\d\d ta sama praca')),
      findsOneWidget,
    );
  });

  testWidgets('wędrówka zaczyna od terenu i podejść', (tester) async {
    final tool = await RecordingTool.showing(tester, _hike);
    expect(find.text('Wędrówka'), findsOneWidget);
    expect(find.text('Teren'), findsOneWidget);
    for (final name in ['Podejścia', 'Zejścia', 'Płasko', 'Postoje']) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    expect(find.textContaining('Podobne podejścia'), findsOneWidget);
    expect(find.textContaining('mniej metrów w górę'), findsOneWidget);

    await tool.tap(
      find.descendant(of: find.byType(InkWell), matching: find.text('2')),
    );
    expect(find.textContaining('Zaznaczenie · 7'), findsOneWidget);
    await tool.tapText('Wskaźniki');
    expect(find.textContaining('na uderzenie'), findsNothing);
  });

  testWidgets('na nartach są zjazdy i wyciągi', (tester) async {
    await RecordingTool.showing(
      tester,
      hikeOf(const [
        (600, 300, 2, 105),
        (300, -300, 9, 150),
        (600, 300, 2, 108),
        (300, -300, 9, 152),
      ], activity: Activity.skiing),
    );
    expect(find.text('Wyciągi'), findsOneWidget);
    expect(find.text('Zjazdy'), findsOneWidget);
    expect(find.text('Podejścia po kolei'), findsNothing);
  });

  testWidgets('po angielsku i dużą czcionką wszystko się mieści', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => currentLanguage = Language.polish);
    for (final recording in [_steady, _hike]) {
      final tool = await RecordingTool.showing(
        tester,
        recording,
        settings: const AppSettings().withLanguage(Language.english),
      );
      tool.expectEnglish();
      if (find.text('Metrics').evaluate().isNotEmpty) {
        await tool.tapText('Metrics');
        tool.expectEnglish();
      }
      await tester.pumpWidget(const SizedBox());
    }
  });
}
