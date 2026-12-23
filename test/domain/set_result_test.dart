import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/formatting.dart';
import 'package:planer_treningow/domain/set_result.dart';

SetResult _reps(int value, {double? weightKg, int? reserve}) => SetResult(
  measure: Measure.reps,
  value: value,
  weightKg: weightKg,
  reserve: reserve,
);

void main() {
  group('podsumowanie', () {
    test('pomija ciężar i RIR, których nie podano', () {
      expect(_reps(8).summary, '8 powt.');
    });

    test('pokazuje ciężar z przecinkiem oraz RIR', () {
      expect(
        _reps(8, weightKg: 62.5, reserve: 2).summary,
        '8 powt. × 62,5 kg · RIR 2',
      );
    });

    test('dobiera jednostkę i nazwę zapasu do rodzaju pomiaru', () {
      final plank = SetResult(measure: Measure.seconds, value: 90, reserve: 5);
      final carry = SetResult(measure: Measure.lengths, value: 1);
      expect(plank.summary, '1 min 30 s · SIR 5');
      expect(carry.summary, '1 długość');
    });
  });

  group('seria do upadku', () {
    test('ma RIR 0 i opis „do upadku”', () {
      final result = SetResult(
        measure: Measure.reps,
        value: 9,
        weightKg: 80,
        reserve: 2,
        toFailure: true,
      );
      expect(result.reserve, 0);
      expect(result.summary, contains('do upadku'));
      expect(result.summary, isNot(contains('RIR')));
    });

    test('tylko w powtórzeniach', () {
      expect(
        () => SetResult(measure: Measure.seconds, value: 30, toFailure: true),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('walidacja', () {
    test('przyjmuje wartości graniczne', () {
      expect(_reps(0).value, 0);
      expect(_reps(9999, weightKg: 1000, reserve: 99).value, 9999);
      expect(_reps(5, weightKg: 0, reserve: 0).weightKg, 0);
    });

    final invalid = {
      'ujemne powtórzenia': () => _reps(-1),
      'za dużo powtórzeń': () => _reps(10000),
      'ujemny ciężar': () => _reps(5, weightKg: -0.5),
      'ciężar ponad 1000 kg': () => _reps(5, weightKg: 1000.5),
      'ciężar NaN': () => _reps(5, weightKg: double.nan),
      'nieskończony ciężar': () => _reps(5, weightKg: double.infinity),
      'ujemny RIR': () => _reps(5, reserve: -1),
    };
    invalid.forEach((name, build) {
      test('odrzuca: $name', () {
        expect(build, throwsA(isA<ValidationException>()));
      });
    });
  });

  test('formatowanie czasu i ciężaru', () {
    expect(formatDuration(Duration.zero), '0 s');
    expect(formatDuration(const Duration(seconds: 45)), '45 s');
    expect(formatDuration(const Duration(minutes: 6)), '6 min');
    expect(formatWeight(60), '60');
    expect(formatWeight(1.25), '1,25');
    expect(formatWeight(1.125), '1,125');
    // Ogony z rachunku na ułamkach dziesiętnych.
    expect(formatWeight(80.3 - 79.9), '0,4');
    expect(formatWeight(3 * 0.1), '0,3');
    expect(formatWeight(-0.0001), '0');
  });

  test('formatowanie dystansu', () {
    expect(formatDistance(999.4), '999 m');
    expect(formatDistance(999.5), '1 km');
    expect(formatDistance(4850), '4,85 km');
    expect(formatDistance(12345), '12,35 km');
  });
}
