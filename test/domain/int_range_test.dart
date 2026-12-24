import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/int_range.dart';

void main() {
  group('IntRange.parse', () {
    test('czyta pojedynczą liczbę', () {
      expect(IntRange.parse('6'), IntRange.exactly(6));
    });

    test('czyta zakres z myślnikiem, półpauzą i spacjami', () {
      expect(IntRange.parse('8-10'), IntRange(8, 10));
      expect(IntRange.parse('8–10'), IntRange(8, 10));
      expect(IntRange.parse(' 8 - 10 '), IntRange(8, 10));
    });

    for (final text in ['', 'abc', '8-', '-8', '8-10-12', '8.5', '99999']) {
      test('odrzuca „$text”', () {
        expect(() => IntRange.parse(text), throwsA(isA<ValidationException>()));
      });
    }
  });

  test('przy pustym polu mówi, co wpisać', () {
    expect(
      () => IntRange.parse(' '),
      throwsA(
        isA<ValidationException>().having(
          (error) => error.message,
          'message',
          'Wpisz liczbę albo zakres.',
        ),
      ),
    );
  });

  test('odrzuca zero i odwrócony zakres', () {
    expect(() => IntRange.exactly(0), throwsA(isA<ValidationException>()));
    expect(() => IntRange(10, 8), throwsA(isA<ValidationException>()));
  });

  test('wypisuje zakres tylko wtedy, gdy granice są różne', () {
    expect(IntRange(8, 10).toString(), '8–10');
    expect(IntRange.exactly(6).toString(), '6');
  });
}
