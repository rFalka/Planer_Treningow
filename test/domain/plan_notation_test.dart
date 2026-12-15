import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/formatting.dart';
import 'package:planer_treningow/domain/plan_notation.dart';

Matcher get _throwsValidation => throwsA(isA<ValidationException>());

void main() {
  group('czas', () {
    final valid = {
      '3 min': 180,
      '90 s': 90,
      '90s': 90,
      '6 minutes': 360,
      '1 minute': 60,
      '60 seconds': 60,
      '1.5 minutes': 90,
      '1,5 min': 90,
      '1 min 30 s': 90,
      '1:30': 90,
      '40 minut': 2400,
    };
    valid.forEach((text, seconds) {
      test('„$text” to $seconds s', () {
        expect(parseDuration(text), Duration(seconds: seconds));
      });
    });

    test('odczytuje to, co sam wypisuje', () {
      for (final seconds in [1, 45, 60, 90, 360, 3601]) {
        final duration = Duration(seconds: seconds);
        expect(parseDuration(formatDuration(duration)), duration);
      }
    });

    for (final text in ['', '3', 'min', '-3 min', '1:75', 'trzy min']) {
      test('odrzuca „$text”', () {
        expect(() => parseDuration(text), _throwsValidation);
      });
    }
  });

  group('RIR/SIR', () {
    test('osobno dla każdej serii, wspólny albo brak', () {
      expect(parseReserve('2-2-1'), [2, 2, 1]);
      expect(parseReserve('2, 2, 1'), [2, 2, 1]);
      expect(parseReserve(' 3 - 2 '), [3, 2]);
      expect(parseReserve('2'), [2]);
      expect(parseReserve('~1'), [1]);
      expect(parseReserve(''), isEmpty);
      expect(parseReserve('-'), isEmpty);
    });

    for (final text in ['dwa', '2-x', '2-', '1.5']) {
      test('odrzuca „$text”', () {
        expect(() => parseReserve(text), _throwsValidation);
      });
    }
  });

  group('uwagi', () {
    test('skleja wiersze złamane przez PDF', () {
      const pasted =
          '- Stand with your back\n'
          'pressed against the\n'
          'wall\n'
          '- Push through the\n'
          'heels';
      expect(parseNotes(pasted), [
        'Stand with your back pressed against the wall',
        'Push through the heels',
      ]);
    });

    test('bez myślników każdy wiersz to osobny punkt', () {
      expect(parseNotes('Pierwsza\n\n  Druga  '), ['Pierwsza', 'Druga']);
    });

    test('tekst przed pierwszym myślnikiem zostaje osobnym punktem', () {
      expect(parseNotes('Wstęp\n- Punkt'), ['Wstęp', 'Punkt']);
    });

    test('pusty tekst i same myślniki nie dają punktów', () {
      expect(parseNotes(''), isEmpty);
      expect(parseNotes(' \n - \n'), isEmpty);
    });
  });
}
