import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/trend.dart';

/// Punkty w kolejnych chwilach od zera.
List<TrendPoint> _points(List<double> values) => [
  for (final (index, value) in values.indexed) (x: index.toDouble(), y: value),
];

void main() {
  test('prosta przechodzi przez punkty, które na niej leżą', () {
    final trend = Trend.through(_points([10, 12, 14, 16]))!;
    expect(trend.slope, closeTo(2, 1e-9));
    expect(trend.at(5), closeTo(20, 1e-9));
    expect(trend.change, closeTo(6, 1e-9));
    expect(trend.scatter, closeTo(0, 1e-9));
  });

  test('zmiana to różnica na prostej, a nie między skrajnymi punktami', () {
    // Od 10 do 16 jest 6, ale prosta rośnie o 1,6 na każdy krok.
    final trend = Trend.through(_points([10, 14, 12, 16]))!;
    expect(trend.change, closeTo(4.8, 1e-9));
  });

  test('kolejność punktów nie ma znaczenia', () {
    final points = _points([10, 12, 15, 16]);
    final trend = Trend.through(points.reversed)!;
    expect(trend.change, closeTo(Trend.through(points)!.change, 1e-9));
    expect(trend.change, greaterThan(0));
  });

  test('odchylenie mówi, jak daleko od prostej są punkty', () {
    // Prosta leży poziomo na 10, a punkty o 1 od niej.
    final trend = Trend.through(_points([11, 9, 9, 11]))!;
    expect(trend.slope, closeTo(0, 1e-9));
    expect(trend.scatter, closeTo(1, 1e-9));
  });

  test('bez dwóch różnych chwil nie ma prostej', () {
    expect(Trend.through(const []), isNull);
    expect(Trend.through(_points([10])), isNull);
    expect(Trend.through(const [(x: 3, y: 1), (x: 3, y: 2)]), isNull);
  });

  test('zwykłe wahania to nie mniej niż błąd pomiaru', () {
    // Suma kwadratów 4, a dwa punkty zużywa sama prosta.
    final trend = Trend.through(_points([11, 9, 9, 11]))!;
    expect(trend.usual(noise: 0.5), closeTo(1.41421356, 1e-6));
    expect(trend.usual(noise: 3), 3);
    // Dwa punkty zawsze leżą na prostej, więc o wahaniach nic nie mówią.
    expect(Trend.through(_points([10, 20]))!.usual(noise: 2), 2);
  });

  group('błąd zmiany', () {
    test('rośnie z wahaniami, ale nie jest mniejszy niż zwykły błąd', () {
      final smooth = Trend.through(_points([10, 11, 12, 13, 14]))!;
      final rough = Trend.through(_points([10, 13, 10, 15, 13]))!;
      expect(rough.margin(noise: 0.1), greaterThan(smooth.margin(noise: 0.1)));
      expect(smooth.margin(noise: 1), greaterThan(smooth.margin(noise: 0.1)));
    });

    test('dla dwóch punktów to różnica dwóch pomiarów', () {
      // Błąd różnicy to błąd pomiaru razy pierwiastek z 2, a przedział to
      // dwa takie błędy.
      final trend = Trend.through(_points([10, 14]))!;
      expect(trend.margin(noise: 1), closeTo(2 * 1.41421356, 1e-6));
    });

    test('więcej punktów daje pewniejszy wynik', () {
      final few = Trend.through(_points([10, 11, 12]))!;
      final many = Trend.through([
        for (var index = 0; index <= 20; index++)
          (x: index / 10, y: 10 + index / 10),
      ])!;
      expect(many.margin(noise: 1), lessThan(few.margin(noise: 1)));
    });
  });
}
