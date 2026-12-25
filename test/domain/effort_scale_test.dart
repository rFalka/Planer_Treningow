import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/effort_scale.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/plan_notation.dart';

final _throwsInvalid = throwsA(isA<ValidationException>());

void main() {
  const rpe = EffortUnit.rpe;
  const rir = EffortUnit.rir;

  test('RPE zamienia się na RIR w zapisie kreatora', () {
    expect(rpe.convert('7-8-9'), '3-2-1');
    expect(rpe.convert('10'), '0');
    expect(rpe.convert('5'), '5');
    expect(rpe.convert('7, 8, 9'), '3-2-1');
    expect(rpe.convert('RPE 7 / 8'), '3-2');
    expect(rpe.convert('@8 @9'), '2-1');
    expect(rpe.convert('7–8–9'), '3-2-1');
    // Kreator rozumie wynik bez poprawek.
    expect(parseReservePlan(rpe.convert('7-8-9')).targets, [3, 2, 1]);
  });

  test('przy połówkach liczą się powtórzenia, których jest się pewnym', () {
    expect(rpe.convert('7,5-8.5-9,5'), '2-1-0');
    expect(rpe.convert('8,5, 9'), '1-1');
    expect(rpe.hasHalves('8-8,5'), isTrue);
    expect(rpe.hasHalves('7,8,9'), isFalse);
    expect(rpe.convert('7,8,9'), '3-2-1');
    expect(rir.hasHalves('8,5'), isFalse);
  });

  test('RIR zamienia się na RPE, a seria do upadku to 10', () {
    expect(rir.convert('3-2-1'), '7-8-9');
    expect(rir.convert('2-2-A'), '8-8-10');
    expect(rir.convert('RIR 0'), '10');
    expect(rir.convert('1 AMRAP'), '9-10');
    expect(rpe.convert('8-A'), '2-0');
    for (final text in ['0', '1-2-3', '5-4']) {
      expect(rpe.convert(rir.convert(text)), text);
    }
  });

  test('odrzuca to, czego skala nie obejmuje', () {
    for (final text in ['', ' ', 'dużo', '8 powt.', '4', '10,5', '11', '-']) {
      expect(() => rpe.convert(text), _throwsInvalid, reason: text);
    }
    for (final text in ['6', '1,5', '3 x 2 kg']) {
      expect(() => rir.convert(text), _throwsInvalid, reason: text);
    }
    // Podpowiedź jest w tej mierze, którą się wpisuje.
    Matcher says(String text) => throwsA(
      isA<ValidationException>().having(
        (error) => error.message,
        'message',
        contains(text),
      ),
    );
    expect(() => rpe.convert('dużo'), says('7-8-9'));
    expect(() => rir.convert('dużo'), says('3-2-1'));
  });

  test('skala zgadza się z przelicznikiem', () {
    for (final level in effortScale) {
      if (level.rpe.contains('–')) continue;
      expect(level.reserve, startsWith(rpe.convert(level.rpe)));
    }
    expect(effortScale, hasLength(10));
  });

  test('druga miara i jej nazwa', () {
    expect(rpe.other, rir);
    expect(rir.other.label, 'RPE');
  });
}
