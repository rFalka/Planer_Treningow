import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/ramp_up.dart';

Matcher get _throwsValidation => throwsA(isA<ValidationException>());

void main() {
  group('wyliczanie ciężaru', () {
    test('sztanga, potem procenty ciężaru docelowego', () {
      final rampUp = RampUp.parse('10 bar, 6 @ 60%, 3 @ 80%', barKg: 20);
      expect(rampUp.weightsFor(60), [20, 35, 47.5]);
    });

    test('masa ciała nie ma ciężaru, a procent dotyczy obciążenia', () {
      final rampUp = RampUp.parse('4 BW, 3 @ 40%, 2 @ 80%');
      expect(rampUp.weightsFor(25), [null, 10, 20]);
    });

    test('przy masie ciała procent liczy się od masy z obciążeniem', () {
      final rampUp = RampUp.parse('5 BW, 4 @ 70%, 3 @ 85%, 2 @ 95%');
      // 80,5 + 23,75 = 104,25 kg; 70% to mniej niż sama masa ciała.
      expect(rampUp.addedWeightsFor(23.75, bodyWeightKg: 80.5, stepKg: 1.25), [
        null,
        null,
        7.5,
        18.75,
      ]);
    });

    test('stały ciężar nie zależy od docelowego', () {
      final rampUp = RampUp.parse('10 bar, 8 @ 42.5 kg, 3 @ 80%', barKg: 20);
      expect(rampUp.weightsFor(60), [20, 42.5, 47.5]);
      expect(rampUp.weightsFor(100), [20, 42.5, 80]);
      // Przy masie ciała to samo obciążenie, bez masy ciała.
      expect(
        RampUp.parse('5 BW, 3 @ 10 kg').addedWeightsFor(25, bodyWeightKg: 80),
        [null, 10],
      );
    });

    test('obciążenie docelowe przy masie ciała nie może być ujemne', () {
      expect(
        () => RampUp.parse('4 @ 80%').addedWeightsFor(-5, bodyWeightKg: 80),
        _throwsValidation,
      );
    });

    test('zaokrągla do najbliższego kroku 2,5 kg', () {
      final rampUp = RampUp.parse('6 @ 70%');
      expect(rampUp.weightsFor(51), [35]); // 35,7
      expect(rampUp.weightsFor(53), [37.5]); // 37,1
    });

    test('liczy kroki od masy nietypowej sztangi', () {
      final rampUp = RampUp.parse('6 @ 70%', barKg: 22);
      expect(rampUp.weightsFor(60), [42]); // 22 + 8 × 2,5
    });

    test('nie schodzi poniżej samej sztangi', () {
      final rampUp = RampUp.parse('6 @ 60%', barKg: 20);
      expect(rampUp.weightsFor(30), [20]);
      expect(rampUp.weightsFor(20), [20]);
    });

    test('odrzuca ciężar docelowy, którego nie da się użyć', () {
      final rampUp = RampUp.parse('10 bar, 6 @ 60%', barKg: 20);
      for (final target in [0.0, -5.0, 19.5, 1000.5, double.nan]) {
        expect(() => rampUp.weightsFor(target), _throwsValidation);
      }
    });
  });

  group('odczyt zapisu z planów', () {
    // Wiersze skopiowane z prawdziwych planów w PDF.
    final fromPlans = {
      'OHP: 10 reps bar, 6 reps @ 60% target, 3 reps @ 80% target':
          '10 bar, 6 @ 60%, 3 @ 80%',
      '4 reps BW, 3 reps @ 30% target, 2 reps @ 60% target,\n'
              '1 rep @ 80% target, 1 rep @ 90% target':
          '4 BW, 3 @ 30%, 2 @ 60%, 1 @ 80%, 1 @ 90%',
      'Pull-up: 4 reps BW, 3 reps @ ~40% added target set weight,\n'
              '2 reps @ ~80% added target set weight':
          '4 BW, 3 @ 40%, 2 @ 80%',
      'Barbell Front Squat / SSB Squat: 8 reps bar, 6 reps @ ~70% target set '
              'weight':
          '8 bar, 6 @ 70%',
      'SSB Step-up: 4 reps per side with the bar, 4 reps per side @ ~70% '
              'target set weight':
          '4 bar, 4 @ 70%',
    };
    fromPlans.forEach((text, expected) {
      test(expected, () {
        expect(RampUp.parse(text, barKg: 20).toString(), expected);
      });
    });

    test('rozumie też skróty i polskie nazwy', () {
      expect(
        RampUp.parse('10x sztanga, 8 masa ciała, 6 60%', barKg: 20).toString(),
        '10 bar, 8 BW, 6 @ 60%',
      );
    });

    test('skrócony zapis odczytuje się z powrotem bez zmian', () {
      const notation = '10 bar, 4 BW, 8 @ 42.5 kg, 5 @ 50 kg, 6 @ 60%';
      expect(RampUp.parse(notation, barKg: 20).toString(), notation);
    });

    test('przecinek w liczbie nie rozdziela serii', () {
      expect(
        RampUp.parse('8 x 42,5 kg,6 60%,3 @ 80 kg').toString(),
        '8 @ 42.5 kg, 6 @ 60%, 3 @ 80 kg',
      );
    });

    for (final text in [
      '',
      ' , ',
      'bar',
      '10',
      '6 @ 0%',
      '6 @ 101%',
      '0 bar',
      '6 @ 0 kg',
      '6 @ 1001 kg',
      '840 kg',
    ]) {
      test('odrzuca „$text”', () {
        expect(() => RampUp.parse(text, barKg: 20), _throwsValidation);
      });
    }
  });

  test('seria z samą sztangą wymaga jej ciężaru', () {
    expect(() => RampUp.parse('10 bar'), _throwsValidation);
    expect(() => RampUp.parse('6 @ 60%', barKg: 0), _throwsValidation);
    expect(() => RampUp.parse('6 @ 60%', barKg: 101), _throwsValidation);
  });

  test('opisuje obciążenie, zanim znany jest ciężar docelowy', () {
    final rampUp = RampUp.parse(
      '10 bar, 4 BW, 6 @ 60%, 5 @ 42.5 kg',
      barKg: 20,
    );
    expect(rampUp.sets.map((set) => set.load.label), [
      'sama sztanga',
      'masa ciała',
      '60% ciężaru docelowego',
      '42,5 kg',
    ]);
  });
}
