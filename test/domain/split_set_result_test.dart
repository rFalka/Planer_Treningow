import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/split_set_result.dart';

final _throwsInvalid = throwsA(isA<ValidationException>());

SplitSetResult _even(
  List<int> values, {
  double? kg = 100,
  int? reserve,
  Side? side,
  Measure measure = Measure.reps,
}) => SplitSetResult.even(
  measure: measure,
  values: values,
  weightKg: kg,
  reserve: reserve,
  side: side,
);

void main() {
  test('wynikiem serii jest suma części i najcięższa z nich', () {
    final result = SplitSetResult(
      measure: Measure.reps,
      parts: const [
        (value: 10, weightKg: 40),
        (value: 8, weightKg: 32.5),
        (value: 7, weightKg: 25),
      ],
    );
    expect(result.value, 25);
    expect(result.weightKg, 40);
    expect(result.summary, '10 × 40 kg + 8 × 32,5 kg + 7 × 25 kg');
  });

  test('z jednym ciężarem podsumowanie podaje go raz', () {
    expect(_even([2, 2, 2]).summary, '2 + 2 + 2 powt. × 100 kg');
    expect(
      _even([3, 2, 1], reserve: 2, side: Side.left).summary,
      '3 + 2 + 1 powt. × 100 kg · RIR 2',
    );
    expect(_even([2, 2], kg: null).summary, '2 + 2 powt.');
    expect(
      _even([6, 5, 6], kg: null, measure: Measure.seconds).summary,
      '6 + 5 + 6 s',
    );
  });

  test('wiele równych części zapisuje się krótko', () {
    expect(_even(List.filled(10, 3), kg: 20).summary, '10 × 3 powt. × 20 kg');
    expect(_even([3, 3, 3, 3, 2], kg: null).summary, '3 + 3 + 3 + 3 + 2 powt.');
  });

  test('zera na końcu to części, których nie było', () {
    expect(_even([12, 4, 3, 0, 0]).parts, hasLength(3));
    expect(_even([12, 0, 3]).parts, hasLength(3));
    expect(_even([12, 0, 3]).value, 15);
  });

  test('seria bez żadnego wyniku albo z niemożliwą liczbą jest błędem', () {
    expect(() => _even([0, 0]), _throwsInvalid);
    expect(() => _even([]), _throwsInvalid);
    expect(() => _even([2, -1, 2]), _throwsInvalid);
    expect(() => _even([2, 2], kg: -5), _throwsInvalid);
  });

  test('ciężar jest nieznany, gdy nie podano go w żadnej części', () {
    expect(_even([2, 2], kg: null).weightKg, isNull);
    final partly = SplitSetResult(
      measure: Measure.reps,
      parts: const [(value: 8, weightKg: 20), (value: 6, weightKg: null)],
    );
    expect(partly.weightKg, 20);
  });

  test('listy części nie da się zmienić z zewnątrz', () {
    final parts = [(value: 2, weightKg: null), (value: 2, weightKg: null)];
    final result = SplitSetResult(measure: Measure.reps, parts: parts);
    parts.removeLast();
    expect(result.parts, hasLength(2));
    expect(() => result.parts.clear(), throwsUnsupportedError);
  });
}
