import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/ui/widgets/draggable_rows.dart';

/// Zapisuje, w jakiej kolejności rysują się wiersze.
class _Recorder extends CustomPainter {
  const _Recorder(this.name, this.painted);

  final String name;
  final List<String> painted;

  @override
  void paint(Canvas canvas, Size size) => painted.add(name);

  @override
  bool shouldRepaint(_Recorder old) => true;
}

void main() {
  late List<String> painted;
  late List<List<String>> changes;

  setUp(() {
    painted = [];
    changes = [];
  });

  /// Trzy wiersze po 50 pikseli, z odstępem 8.
  Future<void> show(WidgetTester tester, {List<String> items = _items}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                DraggableRows(
                  items: items,
                  idOf: (item) => item,
                  onChanged: changes.add,
                  itemBuilder: (_, index) => CustomPaint(
                    painter: _Recorder(items[index], painted),
                    child: SizedBox(height: 50, child: Text(items[index])),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  /// Przytrzymuje wiersz [item] i przesuwa go o [by].
  Future<TestGesture> lift(WidgetTester tester, String item, double by) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.text(item)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(Offset(0, by));
    painted.clear();
    await tester.pumpAndSettle();
    return gesture;
  }

  double topOf(WidgetTester tester, String item) =>
      tester.getTopLeft(find.text(item)).dy;

  testWidgets('podniesiony jedzie za palcem nad pozostałymi', (tester) async {
    await show(tester);
    final gesture = await lift(tester, 'A', 60);
    expect(topOf(tester, 'A'), 60);
    expect(topOf(tester, 'B'), 0);
    expect(topOf(tester, 'C'), 116);
    expect(painted.sublist(painted.length - 3), ['B', 'C', 'A']);
    expect(changes, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(changes, [
      ['B', 'A', 'C'],
    ]);
  });

  testWidgets('puszczony na swoim miejscu niczego nie zmienia', (tester) async {
    await show(tester);
    final gesture = await lift(tester, 'B', 20);
    expect(topOf(tester, 'B'), 78);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(topOf(tester, 'B'), 58);
    expect(changes, isEmpty);
  });

  testWidgets('przerwany gest odkłada wiersz tam, skąd był', (tester) async {
    await show(tester);
    final gesture = await lift(tester, 'A', 110);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(topOf(tester, 'A'), 0);
    expect(topOf(tester, 'B'), 58);
    expect(changes, isEmpty);
  });

  testWidgets('zmiana listy w trakcie przerywa przenoszenie', (tester) async {
    await show(tester);
    final gesture = await lift(tester, 'A', 110);
    await show(tester, items: const ['A', 'C']);
    await tester.pumpAndSettle();
    expect(topOf(tester, 'A'), 0);
    expect(topOf(tester, 'C'), 58);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
    // Następny gest działa od nowa.
    await (await lift(tester, 'A', 60)).up();
    await tester.pumpAndSettle();
    expect(changes, [
      ['C', 'A'],
    ]);
  });
}

const _items = ['A', 'B', 'C'];
