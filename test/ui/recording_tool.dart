import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/widgets/time_chart.dart';

import '../recordings.dart';
import 'cells.dart';
import 'fakes.dart';

/// Obsługa narzędzia do analizy plików .fit w testach ekranu.
class RecordingTool {
  RecordingTool(this.tester);

  /// Narzędzie z już wczytanym plikiem z [recording].
  static Future<RecordingTool> showing(
    WidgetTester tester,
    Recording recording, {
    AppSettings settings = const AppSettings(),
    List<TrainingPlan> plans = const [],
  }) async {
    final tool = RecordingTool(tester);
    await tool.open(settings: settings, plans: plans);
    await tool.choose(fitFileOf(recording));
    return tool;
  }

  final WidgetTester tester;
  final files = FakeFileExchange();
  final sharing = FakeTextSharing();

  /// Otwiera aplikację i narzędzie, na ekranie tak wysokim, żeby od razu
  /// powstały wszystkie karty.
  Future<void> open({
    AppSettings settings = const AppSettings(),
    FakeClientRepository? clients,
    List<TrainingPlan> plans = const [],
  }) async {
    tester.view.physicalSize = const Size(412, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = SettingsController(FakeSettingsRepository());
    await controller.change(settings);
    await tester.pumpWidget(
      PlannerApp(
        plans: FakePlanRepository(plans),
        samples: FakePlanRepository([shortPlan]),
        history: FakeHistoryRepository(),
        clients: clients ?? FakeClientRepository(),
        settings: controller,
        files: files,
        sharing: sharing,
      ),
    );
    await tester.pumpAndSettle();
    await tapText(tr('Narzędzia', 'Tools'));
    await tapText(tr('Analiza pliku .fit', '.fit file analysis'));
  }

  /// Wybiera pierwszy plik albo inny w miejsce otwartego.
  Future<void> choose(Uint8List? file) async {
    files.toOpen = file;
    final first = find.text(tr('Wybierz plik .fit', 'Choose a .fit file'));
    await tap(
      first.evaluate().isEmpty
          ? find.byTooltip(tr('Wybierz inny plik', 'Choose another file'))
          : first,
    );
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(String text) => tap(find.text(text).last);

  /// Układa z komórek schemat z równych interwałów i kładzie go na zapisie.
  /// Długości są w minutach.
  Future<void> buildScheme({
    required String intervals,
    required String work,
    required String rest,
  }) async {
    await tapText('Schemat');
    await tapText('Ułóż własny');
    await tester.addPart('Równe interwały');
    await tester.enterCell('Interwały', intervals);
    await tester.enterCell('Wysiłek: długość', work);
    await tester.enterCell('Przerwa: długość', rest);
    await tapText('Dopasuj do wykresu');
  }

  /// Sprawdza, że nic nie wyszło poza ekran i że nie ma na nim polskich
  /// tekstów oprócz nazwy aplikacji.
  void expectEnglish() {
    expect(tester.takeException(), isNull);
    final polishLetters = RegExp('[ąćęłńóśźżĄĆĘŁŃÓŚŹŻ„]');
    final texts = [
      for (final text in tester.widgetList<RichText>(find.byType(RichText)))
        text.text.toPlainText(),
      for (final tooltip in tester.widgetList<Tooltip>(find.byType(Tooltip)))
        tooltip.message ?? '',
    ];
    expect(
      texts.where(
        (text) =>
            polishLetters.hasMatch(text.replaceFirst('Planer Treningów', '')),
      ),
      isEmpty,
    );
  }

  /// Przeciąga po pierwszym wykresie od [from] do [to] części jego szerokości.
  Future<void> dragOnChart({required double from, required double to}) async {
    final chart = tester.getRect(find.byType(TimeChart).first);
    await tester.dragFrom(
      Offset(chart.left + chart.width * from, chart.center.dy),
      Offset(chart.width * (to - from), 0),
    );
    await tester.pumpAndSettle();
  }
}
