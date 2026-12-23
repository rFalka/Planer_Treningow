import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/ui/widgets/heart_rate_chart.dart';

Duration _s(int seconds) => Duration(seconds: seconds);

void main() {
  /// Chwile, o które wykres zapytał, żeby pokazać podpowiedź.
  late List<Duration> asked;
  late List<TimeRange?> selections;

  setUp(() {
    asked = [];
    selections = [];
  });

  Future<Rect> show(
    WidgetTester tester, {
    List<int>? beats,
    TimeRange? window,
    HeartRateZones? zones,
    bool isSelectable = false,
  }) async {
    final values = beats ?? [for (var i = 0; i < 600; i++) 120 + i ~/ 10];
    TimeRange? selection;
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 360,
            child: StatefulBuilder(
              builder: (_, setState) => HeartRateChart(
                lines: [(beats: values, color: Colors.orange, width: 2)],
                window: window ?? (from: Duration.zero, to: _s(values.length)),
                zones: zones,
                bands: [(from: _s(60), to: _s(120), label: '1')],
                describe: (moment) {
                  asked.add(moment);
                  return '$moment';
                },
                semanticsLabel: 'tętno średnie 150',
                selection: selection,
                onSelected: isSelectable
                    ? (range) => setState(() {
                        selection = range;
                        selections.add(range);
                      })
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
    return tester.getRect(find.byType(HeartRateChart));
  }

  testWidgets('dotknięcie i kursor pokazują najbliższą sekundę', (
    tester,
  ) async {
    final box = await show(tester);
    await tester.tapAt(Offset(box.right - 1, box.center.dy));
    await tester.pump();
    expect(asked.last, _s(600));
    // Dotknięcie podpisów osi pokazuje początek, a nie czas ujemny.
    await tester.tapAt(Offset(box.left + 1, box.center.dy));
    await tester.pump();
    expect(asked.last, Duration.zero);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: box.center);
    await mouse.moveTo(box.center + const Offset(10, 0));
    await tester.pump();
    expect(asked.last, greaterThan(_s(250)));
    expect(asked.last, lessThan(_s(400)));
    final count = asked.length;
    await mouse.moveTo(box.bottomRight + const Offset(100, 100));
    await tester.pump();
    expect(asked, hasLength(count));
  });

  testWidgets('bez zaznaczania przeciągnięcie przesuwa podpowiedź', (
    tester,
  ) async {
    final box = await show(tester);
    final gesture = await tester.startGesture(
      Offset(box.left + 60, box.center.dy),
    );
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    final first = asked.last;
    await gesture.moveBy(const Offset(150, 0));
    await tester.pump();
    expect(asked.last, greaterThan(first + _s(200)));
    await gesture.up();
    await tester.pump();
    expect(selections, isEmpty);
  });

  testWidgets('zaznacza od miejsca, w którym stanął palec, w obie strony', (
    tester,
  ) async {
    final box = await show(tester, isSelectable: true);
    await tester.dragFrom(box.center, const Offset(80, 0));
    await tester.pump();
    final right = selections.last!;
    await tester.dragFrom(box.center, const Offset(-80, 0));
    await tester.pump();
    final left = selections.last!;
    // Wspólny koniec to ta sama sekunda: tam, gdzie zaczął się gest.
    expect(left.to, right.from);
    expect(left.from, lessThan(left.to));
    expect(right.to, greaterThan(right.from));
  });

  testWidgets('drgnięcie palca nie zostawia zaznaczenia', (tester) async {
    final box = await show(
      tester,
      isSelectable: true,
      window: (from: _s(100), to: _s(130)),
    );
    final gesture = await tester.startGesture(box.center);
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.up();
    await tester.pump();
    expect(selections, isNotEmpty);
    expect(selections.last, isNull);
  });

  testWidgets('czyta się na głos jednym zdaniem', (tester) async {
    await show(tester);
    expect(find.bySemanticsLabel('tętno średnie 150'), findsOneWidget);
  });

  testWidgets('rysuje także puste i bardzo krótkie fragmenty', (tester) async {
    final zones = HeartRateZones.fromMax(190);
    await show(tester, beats: List.filled(60, 0), zones: zones);
    await show(tester, beats: [150], zones: zones);
    await show(tester, beats: List.filled(60, 150), zones: zones);
    await show(tester, window: (from: _s(50), to: _s(50)), zones: zones);
    await show(tester, window: (from: _s(500), to: _s(900)));
    await show(
      tester,
      beats: [for (var i = 0; i < 9000; i++) i % 50 == 0 ? 0 : 60 + i % 140],
      zones: zones,
    );
    expect(tester.takeException(), isNull);
  });
}
