import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/tempo.dart';

void main() {
  test('zachowuje zapis z planu i ignoruje wielkość liter', () {
    expect(Tempo.parse('20x1').toString(), '20x1');
    expect(Tempo.parse(' 20X1 '), Tempo.parse('20x1'));
    expect(Tempo.parse('2121').toString(), '2121');
  });

  test('tłumaczy każdą fazę na zwykły język', () {
    expect(
      Tempo.parse('20x1').description,
      'Faza ekscentryczna: 2 s\n'
      'Pauza po niej: brak\n'
      'Faza koncentryczna: najszybciej, jak się da\n'
      'Pauza po niej: 1 s',
    );
  });

  for (final text in ['', '20x', '20x11', '2ax1', '-', '2 x1']) {
    test('odrzuca „$text”', () {
      expect(() => Tempo.parse(text), throwsA(isA<ValidationException>()));
    });
  }

  test('różne tempa nie są sobie równe', () {
    expect(Tempo.parse('20x1'), isNot(Tempo.parse('21x1')));
  });
}
