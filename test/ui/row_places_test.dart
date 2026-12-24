import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/ui/widgets/row_places.dart';

void main() {
  /// Niski, wysoki i średni: 0–100, 110–510 i 520–720.
  RowPlaces lifting(int index) => RowPlaces(
    const [
      (top: 0, height: 100),
      (top: 110, height: 400),
      (top: 520, height: 200),
    ],
    lifted: index,
    spacing: 10,
  );

  test('wysoki wyprzedza niski, gdy minie jego połowę', () {
    final places = lifting(1);
    expect(places.targetAt(-59), 1);
    expect(places.targetAt(-61), 0);
    expect(places.targetAt(-110), 0);
    expect(places.targetAt(109), 1);
    expect(places.targetAt(111), 2);
  });

  test('przechodzi przez kilka naraz', () {
    int down(double by) => lifting(0).targetAt(by);
    expect([down(0), down(209), down(211)], [0, 0, 1]);
    expect([down(519), down(521)], [1, 2]);
    int up(double by) => lifting(2).targetAt(-by);
    expect([up(209), up(211), up(469), up(471)], [2, 1, 1, 0]);
  });

  test('nie wyjeżdża poza listę', () {
    expect(lifting(1).within(-500), -110);
    expect(lifting(1).within(500), 210);
    expect(lifting(1).within(-30), -30);
    expect(lifting(0).within(-1), 0);
  });

  test('pozostałe rozsuwają się o jego wysokość z odstępem', () {
    List<double> shifts(int lifted, int target) => [
      for (var index = 0; index < 3; index++)
        lifting(lifted).shiftOf(index, target: target),
    ];
    expect(shifts(1, 1), [0, 0, 0]);
    expect(shifts(1, 0), [410, 0, 0]);
    expect(shifts(0, 2), [0, -110, -110]);
    expect(shifts(2, 0), [210, 210, 0]);
  });

  test('puszczony staje tam, gdzie będzie po zmianie kolejności', () {
    expect(lifting(1).offsetAt(1), 0);
    expect(lifting(1).offsetAt(0), -110);
    expect(lifting(1).offsetAt(2), 210);
    expect(lifting(0).offsetAt(1), 410);
    expect(lifting(2).offsetAt(0), -520);
  });
}
