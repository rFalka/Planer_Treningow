import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/set_correction.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_model.dart';

const _corrector = SetCorrector();

/// Krzywa jak w modelu eksperymentalnym: k = 36, poprawka +1.
const _curve = StrengthState(oneRepMaxKg: 1, k: 36, reserveCorrection: 1);

StrengthExercise _exercise({
  IntRange? reps,
  int sets = 4,
  List<int> reserve = const [2],
  Set<int> amrap = const {},
  bool usesBodyweight = false,
  bool perSide = false,
}) => StrengthExercise(
  name: 'Back Squat',
  reps: reps ?? IntRange(6, 8),
  sets: sets,
  reserveTargets: reserve,
  amrapSets: amrap,
  tracksWeight: true,
  usesBodyweight: usesBodyweight,
  perSide: perSide,
);

SetResult _set(int reps, double kg, int? rir, {Side? side}) => SetResult(
  measure: Measure.reps,
  value: reps,
  weightKg: kg,
  reserve: rir,
  side: side,
);

SetCorrection? _after(
  StrengthExercise exercise,
  List<SetResult> today, {
  StrengthState? curve = _curve,
  double? bodyWeightKg,
}) => _corrector.after(
  exercise: exercise,
  today: today,
  nextSetIndex: exercise.perSide ? today.length ~/ 2 : today.length,
  curve: curve,
  bodyWeightKg: bodyWeightKg,
);

void main() {
  group('po pierwszej serii', () {
    test('seria zgodna z planem nie daje propozycji', () {
      expect(_after(_exercise(), [_set(8, 100, 2)]), isNull);
    });

    test('RIR o 2 wyżej: ciężar w górę, najwyżej o skok', () {
      final correction = _after(_exercise(), [_set(8, 100, 4)])!;

      expect(correction.weightKg, 102.5);
      expect(correction.reps, isNull);
      expect(correction.reason, 'Seria 1: RIR 4 zamiast 2');
      expect(correction.label, 'Następna seria: 102,5 kg?');
    });

    test('RIR o 1 niżej: ciężar w dół', () {
      final correction = _after(_exercise(), [_set(8, 100, 1)])!;

      expect(correction.weightKg, 97.5);
    });

    test('różnica mniejsza niż skok: zmienia się cel powtórzeń', () {
      // Przy 40 kg różnica 1 RIR to niecały kilogram.
      final correction = _after(_exercise(reps: IntRange(6, 10)), [
        _set(7, 40, 3),
      ])!;

      expect(correction.weightKg, isNull);
      expect(correction.reps, 8);
      expect(correction.label, 'Następna seria: 8 powt.?');
    });

    test('poniżej zakresu: lżej, na dolną granicę', () {
      final correction = _after(_exercise(), [_set(4, 100, 2)])!;

      expect(correction.reason, 'Seria 1: 4 powt., poniżej zakresu');
      expect(correction.weightKg, lessThan(100));
      expect(correction.reps, 6);
    });
  });

  group('po kolejnych seriach', () {
    test('różnica o 1 RIR już nie wystarcza', () {
      expect(_after(_exercise(), [_set(8, 100, 2), _set(8, 100, 3)]), isNull);
    });

    test('różnica o 2 RIR tak', () {
      final correction = _after(_exercise(), [
        _set(8, 100, 2),
        _set(8, 100, 0),
      ])!;

      expect(correction.reason, 'Seria 2: RIR 0 zamiast 2');
      expect(correction.weightKg, lessThan(100));
    });

    test('następny RIR z planu dla tej serii', () {
      final exercise = _exercise(reserve: const [3, 3, 1, 1]);
      final correction = _after(exercise, [_set(7, 100, 3), _set(7, 100, 3)]);
      // Druga seria zgodna z planem, więc trzecia bez propozycji, choć ma
      // niższy RIR w planie.
      expect(correction, isNull);
    });
  });

  test('ciężar do RIR celuje w górę zakresu', () {
    final exercise = _exercise(reps: IntRange(5, 5), reserve: const [2]);
    final correction = _after(exercise, [_set(5, 100, 0)])!;

    expect(correction.weightKg, lessThan(100));
    expect(correction.reps, isNull);
  });

  test('bez krzywej z historii liczy wzorem Epleya', () {
    final correction = _after(_exercise(), [_set(8, 100, 4)], curve: null)!;

    expect(correction.weightKg, 102.5);
  });

  test('z masą ciała zmienia samo obciążenie', () {
    final pullUp = _exercise(usesBodyweight: true, reps: IntRange(5, 8));
    final correction = _after(pullUp, [_set(5, 20, 0)], bodyWeightKg: 80)!;

    expect(correction.weightKg, lessThan(20));
    expect(_after(pullUp, [_set(5, 20, 0)]), isNull);
  });

  test('nie poprawia przed serią AMRAP ani po ostatniej serii', () {
    final exercise = _exercise(
      sets: 3,
      reserve: const [2, 2, 0],
      amrap: const {2},
    );
    expect(_after(exercise, [_set(8, 100, 2), _set(8, 100, 5)]), isNull);
    expect(_after(_exercise(sets: 1), [_set(8, 100, 5)]), isNull);
  });

  test(
    'w ćwiczeniu jednostronnym czeka na obie strony i patrzy na słabszą',
    () {
      final lunge = _exercise(perSide: true);
      expect(_after(lunge, [_set(8, 20, 4, side: Side.left)]), isNull);

      final correction = _after(lunge, [
        _set(8, 20, 4, side: Side.left),
        _set(8, 20, 2, side: Side.right),
      ]);
      expect(correction, isNull);
    },
  );

  group('w czasie ulgi po przerwie', () {
    SetCorrection? relieved(List<SetResult> today) =>
        const SetCorrector(onlyDown: true).after(
          exercise: _exercise(),
          today: today,
          nextSetIndex: today.length,
          curve: _curve,
        );

    test('duży zapas nie proponuje cięższej serii ani więcej powtórzeń', () {
      expect(relieved([_set(8, 80, 4)]), isNull);
      expect(relieved([_set(6, 80, 3)]), isNull);
      expect(relieved([_set(8, 80, 4), _set(8, 80, 6)]), isNull);
    });

    test('za ciężka seria dalej obniża ciężar', () {
      expect(relieved([_set(8, 80, 0)])!.weightKg, lessThan(80));
      expect(relieved([_set(4, 80, 0)])!.weightKg, lessThan(80));
    });
  });
}
