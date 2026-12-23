import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/ui/app.dart';
import 'package:planer_treningow/ui/settings_controller.dart';
import 'package:planer_treningow/ui/widgets/number_field.dart';
import 'package:planer_treningow/ui/widgets/time_chart.dart';

import '../recordings.dart';
import 'fakes.dart';

void main() {
  late FakeFileExchange files;

  /// 6 × 3 min z rozgrzewką 10 min i rozchodzeniem 7 min.
  final run = recordingOf(
    [(600, 0.5), ...intervalsOf(6, 180, rest: 180), (420, 0.4)],
    channels: const {Channel.heartRate, Channel.speed, Channel.cadence},
    zones: HeartRateZones.fromMax(195),
  );

  setUp(() => files = FakeFileExchange());

  Future<void> openTool(
    WidgetTester tester, {
    AppSettings settings = const AppSettings(),
    FakeClientRepository? clients,
  }) async {
    // Wysoki ekran buduje od razu wszystkie karty.
    tester.view.physicalSize = const Size(412, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = SettingsController(FakeSettingsRepository());
    await controller.change(settings);
    await tester.pumpWidget(
      PlannerApp(
        plans: FakePlanRepository(),
        samples: FakePlanRepository([shortPlan]),
        history: FakeHistoryRepository(),
        clients: clients ?? FakeClientRepository(),
        settings: controller,
        files: files,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Narzędzia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Analiza pliku .fit'));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, Uint8List? file) async {
    files.toOpen = file;
    final first = find.text('Wybierz plik .fit');
    await tester.tap(
      first.evaluate().isEmpty ? find.byTooltip('Wybierz inny plik') : first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  /// Przeciąga po pierwszym wykresie od [from] do [to] części jego szerokości.
  Future<void> dragOnChart(
    WidgetTester tester, {
    required double from,
    required double to,
  }) async {
    final chart = tester.getRect(find.byType(TimeChart).first);
    final y = chart.center.dy;
    await tester.dragFrom(
      Offset(chart.left + chart.width * from, y),
      Offset(chart.width * (to - from), 0),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('plik daje podsumowanie, wykresy i znalezione interwały', (
    tester,
  ) async {
    await openTool(tester);
    expect(find.textContaining('nigdzie się nie zapisuje'), findsOneWidget);
    await choose(tester, fitFileOf(run));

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
    await openTool(tester);
    await choose(tester, fitFileOf(run));
    await tester.tap(find.widgetWithText(FilterChip, 'Kadencja'));
    await tester.pumpAndSettle();
    expect(find.byType(TimeChart), findsNWidgets(4));
    for (final name in ['Kadencja', 'Tempo']) {
      await tester.tap(find.widgetWithText(FilterChip, name));
      await tester.pumpAndSettle();
    }
    expect(find.byType(TimeChart), findsNWidgets(2));
    final last = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Tętno'),
    );
    expect(last.onSelected, isNull);
  });

  testWidgets('wskazanie chwili widać na wszystkich wykresach', (tester) async {
    await openTool(tester);
    await choose(tester, fitFileOf(run));
    final chart = tester.getRect(find.byType(TimeChart).first);
    await tester.tapAt(chart.center);
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'^2\d:\d\d · ')), findsNWidgets(2));
  });

  group('tabela interwałów', () {
    testWidgets('pokazuje pracę, tętno i średnie', (tester) async {
      await openTool(tester);
      await choose(tester, fitFileOf(run));
      expect(find.text('Droga'), findsOneWidget);
      expect(find.text('⌀'), findsOneWidget);
      expect(find.text('3:00'), findsWidgets);
      await tapText(tester, 'Tętno');
      expect(find.text('Spadek'), findsOneWidget);
      expect(find.text('≥90%'), findsOneWidget);
    });

    testWidgets('dotknięty wiersz zaznacza interwał na wykresie', (
      tester,
    ) async {
      await openTool(tester);
      await choose(tester, fitFileOf(run));
      await tester.tap(
        find.descendant(of: find.byType(InkWell), matching: find.text('2')),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining(RegExp(r'^Interwał 2 · 1[56]:\d\d–2[12]:\d\d$')),
        findsOneWidget,
      );
      await tapText(tester, 'Usuń interwał');
      expect(find.textContaining('ręcznie: 5 interwałów'), findsOneWidget);
      await tapText(tester, 'Wykryj od nowa');
      expect(find.textContaining('Znalezione: 6'), findsOneWidget);
    });
  });

  testWidgets('zaznaczony fragment da się dodać i przybliżyć', (tester) async {
    await openTool(tester);
    await choose(tester, fitFileOf(run));
    await dragOnChart(tester, from: 0.2, to: 0.28);
    expect(find.textContaining('Zaznaczenie · '), findsOneWidget);
    await tapText(tester, 'Dodaj interwał');
    expect(find.textContaining('ręcznie: 7 interwałów'), findsOneWidget);

    await dragOnChart(tester, from: 0.4, to: 0.8);
    await tapText(tester, 'Przybliż');
    final chart = tester.widget<TimeChart>(find.byType(TimeChart).first);
    expect(chart.window.from, greaterThan(const Duration(minutes: 5)));
    await tapText(tester, 'Cały wykres');
    expect(
      tester.widget<TimeChart>(find.byType(TimeChart).first).window,
      run.whole,
    );
  });

  group('wpisany protokół', () {
    Future<void> enter(WidgetTester tester, String text) async {
      await tapText(tester, 'Protokół');
      await tester.enterText(find.byType(TextField), text);
      await tapText(tester, 'Dopasuj do wykresu');
    }

    testWidgets('trafia w swoje miejsce i daje się przesunąć', (tester) async {
      await openTool(tester);
      await choose(tester, fitFileOf(run));
      await enter(tester, '6 x 3 min, 3 min');
      expect(find.text('Pierwszy odcinek od 10:00.'), findsOneWidget);
      await tester.tap(find.byTooltip('Przesuń o 5 s później'));
      await tester.pumpAndSettle();
      expect(find.text('Pierwszy odcinek od 10:05.'), findsOneWidget);
      expect(find.textContaining('słabo pasuje'), findsNothing);
    });

    testWidgets('mówi, gdy nie pasuje', (tester) async {
      await openTool(tester);
      await choose(tester, fitFileOf(run));
      await enter(tester, '5 x 6 min, 1 min');
      expect(find.textContaining('słabo pasuje'), findsOneWidget);
    });

    testWidgets('niezrozumiały albo za długi daje błąd przy polu', (
      tester,
    ) async {
      await openTool(tester);
      await choose(tester, fitFileOf(run));
      await enter(tester, 'dużo');
      expect(find.textContaining('Nie widzę długości'), findsOneWidget);
      await enter(tester, '10 x 10 min, 5 min');
      expect(find.textContaining('dłuższy niż zapis'), findsOneWidget);
      expect(find.textContaining('Interwały nałożone'), findsOneWidget);
    });

    testWidgets('bez podziału zostaje jeden wysiłek', (tester) async {
      await openTool(tester);
      await choose(tester, fitFileOf(run));
      await tapText(tester, 'Bez podziału');
      expect(find.text('Interwały nałożone na siebie'), findsNothing);
      expect(find.textContaining('jeden ciągły wysiłek'), findsOneWidget);
      expect(find.text('Średnio w wysiłku'), findsOneWidget);
    });
  });

  testWidgets('szukać można po jednym kanale', (tester) async {
    await openTool(tester);
    await choose(tester, fitFileOf(run));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tętno'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Znalezione: 6'), findsOneWidget);
  });

  group('strefy', () {
    Future<void> openMetrics(WidgetTester tester) =>
        tapText(tester, 'Wskaźniki');

    testWidgets('są z zegarka, bo plik może być cudzy', (tester) async {
      await openTool(
        tester,
        settings: const AppSettings().withHeartRateZones(
          HeartRateZones.fromMax(180),
        ),
      );
      await choose(tester, fitFileOf(run));
      await openMetrics(tester);
      expect(find.text('Strefy z zegarka, maks. 195'), findsOneWidget);
      await tapText(tester, 'Zmień strefy');
      await tapText(tester, 'Moje strefy');
      expect(find.text('Moje strefy, maks. 180'), findsOneWidget);
    });

    testWidgets('własne, gdy tętno maksymalne jest to samo', (tester) async {
      await openTool(
        tester,
        settings: const AppSettings().withHeartRateZones(
          HeartRateZones(195, const [90, 120, 140, 160, 180]),
        ),
      );
      await choose(tester, fitFileOf(run));
      await openMetrics(tester);
      expect(find.text('Moje strefy, maks. 195'), findsOneWidget);
    });

    testWidgets('da się wpisać inne, tylko do tego pliku', (tester) async {
      await openTool(tester);
      await choose(tester, fitFileOf(run));
      await openMetrics(tester);
      await tapText(tester, 'Zmień strefy');
      await tapText(tester, 'Wpisz inne…');
      await tester.enterText(
        find.descendant(
          of: find.byType(NumberField).first,
          matching: find.byType(TextField),
        ),
        '201',
      );
      await tester.pumpAndSettle();
      await tapText(tester, 'Zapisz');
      expect(find.text('Wpisane strefy, maks. 201'), findsOneWidget);
    });
  });

  testWidgets('zły plik daje komunikat i nie zamyka narzędzia', (tester) async {
    await openTool(tester);
    await choose(tester, Uint8List.fromList(List.filled(40, 7)));
    expect(find.textContaining('To nie jest plik .fit'), findsOneWidget);
    await choose(tester, fitFileOf(run));
    expect(find.text('Bieg'), findsOneWidget);
    await choose(tester, Uint8List.fromList(List.filled(40, 7)));
    expect(find.textContaining('To nie jest plik .fit'), findsOneWidget);
    expect(find.text('Bieg'), findsOneWidget, reason: 'poprzedni zostaje');
  });

  testWidgets('z pliku z kilkoma treningami wybiera się jeden', (tester) async {
    final bike = recordingOf(const [(900, 0.6)], activity: Activity.cycling);
    final after = recordingOf(const [
      (600, 0.7),
    ], start: bike.end.add(const Duration(minutes: 1)));
    await openTool(tester);
    await choose(tester, fitFileWith([bike, after]));
    expect(find.text('Rower · 15:00'), findsOneWidget);
    await tapText(tester, 'Bieg · 10:00');
    expect(find.textContaining('· 10:00'), findsOneWidget);
  });

  testWidgets('samo tętno też wystarcza', (tester) async {
    await openTool(tester);
    await choose(
      tester,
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
    await openTool(tester);
    await choose(
      tester,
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
    await openTool(tester);
    await choose(tester, fitFileOf(run));
    expect(tester.takeException(), isNull);
    await tapText(tester, 'Wskaźniki');
    expect(tester.takeException(), isNull);
  });

  test('zapis z plików testowych jest taki, jak zakładają testy', () {
    expect(run.length, const Duration(minutes: 50));
    expect(run.has(Channel.cadence), isTrue);
    expect(Recording.isDate(run.start), isTrue);
  });
}
