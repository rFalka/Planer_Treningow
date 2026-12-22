import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/plates.dart';

void main() {
  PlateSolution solve(
    double total, {
    double bar = 20,
    Iterable<double> plates = standardPlates,
  }) => PlateCalculator(barKg: bar, plates: plates).solve(total);

  test('dokładny ciężar: talerze na stronę od najcięższego', () {
    final exact = solve(107.5).exact!;
    expect(exact.platesPerSide, [25, 15, 2.5, 1.25]);
    expect(exact.totalKg, 107.5);
    expect(solve(60).exact!.platesPerSide, [20]);
  });

  test('liczba talerzy jest najmniejsza, a przy remisie wygrywa cięższy', () {
    expect(solve(100).exact!.platesPerSide, [25, 15]);
    expect(solve(220).exact!.platesPerSide, [25, 25, 25, 25]);
  });

  test('każda sztanga daje inne talerze', () {
    expect(standardBar, 20);
    expect(barWeights, [10, 15, 20, 25]);
    expect(solve(60, bar: 10).exact!.platesPerSide, [25]);
    expect(solve(60, bar: 15).exact!.platesPerSide, [20, 2.5]);
    expect(solve(60, bar: 25).exact!.platesPerSide, [15, 2.5]);
  });

  test('sama sztanga to brak talerzy', () {
    expect(solve(20).exact!.platesPerSide, isEmpty);
    expect(solve(20, plates: []).exact!.totalKg, 20);
  });

  test('bez pasującego talerza podaje najbliższy ciężar w dół i w górę', () {
    final solution = solve(101);
    expect(solution.exact, isNull);
    expect(solution.lighter!.totalKg, 100);
    expect(solution.heavier!.totalKg, 102.5);

    final coarse = solve(65, plates: [20, 10]);
    expect(coarse.lighter!.totalKg, 60);
    expect(coarse.heavier!.totalKg, 80);
  });

  test('gdy brakuje talerzy, nie utyka na największym', () {
    // Zachłannie 25, a potem brakuje 5; 20 + 10 pasuje.
    expect(solve(80, plates: [25, 20, 10]).exact!.platesPerSide, [20, 10]);
  });

  test('ciężar mniejszy od sztangi', () {
    final solution = solve(15);
    expect(solution.exact, isNull);
    expect(solution.lighter, isNull);
    expect(solution.heavier!.totalKg, 20);
  });

  test('bez talerzy zostaje sama sztanga', () {
    final solution = solve(60, plates: []);
    expect(solution.exact, isNull);
    expect(solution.lighter!.totalKg, 20);
    expect(solution.heavier, isNull);
  });

  test('za duży ciężar daje komunikat, a nie długie liczenie', () {
    expect(solve(1000).exact!.totalKg, 1000);
    expect(() => solve(1000.5), throwsA(isA<ValidationException>()));
  });

  test('takie same talerze mają liczbę sztuk', () {
    expect(solve(170).exact!.counted, [(25.0, 3)]);
    expect(solve(150).exact!.counted, [(25.0, 2), (15.0, 1)]);
  });

  test('wynik zawsze zgadza się z sumą talerzy', () {
    for (var total = 20.0; total <= 320; total += 2.5) {
      final exact = solve(total).exact!;
      expect(exact.totalKg, total);
      expect(
        exact.platesPerSide,
        [...exact.platesPerSide]..sort((a, b) => b.compareTo(a)),
      );
    }
  });
}
