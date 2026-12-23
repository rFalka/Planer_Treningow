import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/split_set_result.dart';
import 'package:planer_treningow/domain/technique/technique.dart';
import 'package:planer_treningow/domain/technique/technique_notation.dart';

final _throwsInvalid = throwsA(isA<ValidationException>());

const _halfMinute = Duration(seconds: 30);
const _tenSeconds = Duration(seconds: 10);

Cluster _cluster([List<int> reps = const [2, 2, 2]]) =>
    Cluster(reps: reps, pause: _halfMinute);

RestPause _restPause({int miniSets = 4}) => RestPause(
  reps: IntRange(12, 15),
  miniSets: miniSets,
  miniReps: IntRange(3, 5),
  pause: const Duration(seconds: 15),
);

DropSet _dropSet({int drops = 2, double reduction = 0.2}) =>
    DropSet(reps: IntRange(8, 10), drops: drops, reduction: reduction);

TimedReps _timedReps({int count = 3, Duration pause = Duration.zero}) =>
    TimedReps(count: count, seconds: IntRange(4, 6), pause: pause);

Emom _emom({int rounds = 10}) => Emom(reps: 3, rounds: rounds);

SplitSetResult _parts(
  List<int> values, {
  Measure measure = Measure.reps,
  double? kg = 100,
}) => SplitSetResult(
  measure: measure,
  parts: [for (final value in values) (value: value, weightKg: kg)],
);

/// Czas i rola kolejnych odcinków zegara techniki.
List<(String, int)> _steps(ClockedTechnique technique, Duration preparation) =>
    [
      for (final step in technique.protocolAfter(preparation).steps)
        (step.role.name, step.length.duration!.inSeconds),
    ];

void main() {
  group('Zapis celu', () {
    test('klaster to mini-serie w nawiasie i krótka przerwa obok', () {
      expect(_cluster().goal, '(2 + 2 + 2) powt.');
      expect(_cluster().detail, '30 s między mini-seriami');
      expect(_cluster([3, 2, 1]).goal, '(3 + 2 + 1) powt.');
    });

    test('długi klaster z równych mini-serii mieści się w wierszu', () {
      expect(_cluster(List.filled(10, 1)).goal, '(10 × 1) powt.');
      expect(_cluster([2, 2, 2, 2]).goal, '(2 + 2 + 2 + 2) powt.');
      expect(_cluster([2, 2, 2, 2, 1]).goal, '(2 + 2 + 2 + 2 + 1) powt.');
    });

    test('pozostałe techniki', () {
      expect(_restPause().goal, '(12–15 + 4 × 3–5) powt.');
      expect(_restPause().detail, '15 s między mini-seriami');
      expect(_dropSet().goal, '8–10 powt. + 2 zrzuty −20%');
      expect(_dropSet(drops: 1, reduction: 0.125).goal, contains('−12,5%'));
      expect(_dropSet(drops: 1).goal, '8–10 powt. + 1 zrzut −20%');
      expect(_dropSet(drops: 5).goal, '8–10 powt. + 5 zrzutów −20%');
      expect(_timedReps().goal, '(3 × 4–6 s)');
      expect(_timedReps().detail, isNull);
      expect(
        _timedReps(pause: _tenSeconds).detail,
        '10 s między powtórzeniami',
      );
      expect(TimedAmrap(const Duration(minutes: 1)).goal, contains('w 1 min'));
      expect(_emom().goal, '10 × 3 powt. co 1 min');
    });

    test('po angielsku', () {
      currentLanguage = Language.english;
      addTearDown(() => currentLanguage = Language.polish);
      expect(_cluster().goal, '(2 + 2 + 2) reps');
      expect(_dropSet(drops: 1).goal, '8–10 reps + 1 drop −20%');
      expect(TimedAmrap(_halfMinute).goal, 'max reps in 30 s');
      expect(_emom().goal, '10 × 3 reps every 1 min');
    });
  });

  group('Niemożliwe liczby', () {
    test('klaster', () {
      expect(() => _cluster([5]), _throwsInvalid);
      expect(() => _cluster(List.filled(13, 1)), _throwsInvalid);
      expect(() => _cluster([2, 0]), _throwsInvalid);
      expect(() => _cluster([2, 51]), _throwsInvalid);
      expect(() => Cluster(reps: [2, 2], pause: Duration.zero), _throwsInvalid);
      expect(
        () => Cluster(reps: [2, 2], pause: const Duration(minutes: 6)),
        _throwsInvalid,
      );
    });

    test('rest-pause i drop set', () {
      expect(() => _restPause(miniSets: 0), _throwsInvalid);
      expect(() => _restPause(miniSets: 21), _throwsInvalid);
      expect(() => _dropSet(drops: 0), _throwsInvalid);
      expect(() => _dropSet(drops: 7), _throwsInvalid);
      expect(() => _dropSet(reduction: 0.04), _throwsInvalid);
      expect(() => _dropSet(reduction: 0.61), _throwsInvalid);
    });

    test('techniki z zegarem', () {
      expect(() => _timedReps(count: 0), _throwsInvalid);
      expect(() => _timedReps(count: 31), _throwsInvalid);
      expect(
        () => TimedReps(count: 2, seconds: IntRange(5, 601)),
        _throwsInvalid,
      );
      expect(() => TimedAmrap(const Duration(seconds: 4)), _throwsInvalid);
      expect(() => TimedAmrap(const Duration(minutes: 61)), _throwsInvalid);
      expect(() => _emom(rounds: 1), _throwsInvalid);
      expect(() => _emom(rounds: 61), _throwsInvalid);
      expect(() => Emom(reps: 0, rounds: 5), _throwsInvalid);
      expect(
        () => Emom(reps: 3, rounds: 5, interval: const Duration(seconds: 9)),
        _throwsInvalid,
      );
    });
  });

  group('Seria zrobiona w całości', () {
    test('klaster: każda mini-seria co najmniej taka jak w planie', () {
      expect(_cluster().isFull(_parts([2, 2, 2])), isTrue);
      expect(_cluster().isFull(_parts([3, 2, 2])), isTrue);
      expect(_cluster().isFull(_parts([3, 2, 1])), isFalse);
      expect(_cluster().isFull(_parts([2, 2])), isFalse);
      expect(
        _cluster().isFull(SetResult(measure: Measure.reps, value: 6)),
        isFalse,
      );
    });

    test('rest-pause: górne granice i wszystkie mini-serie', () {
      expect(_restPause().isFull(_parts([15, 5, 5, 5, 5])), isTrue);
      expect(_restPause().isFull(_parts([15, 5, 5, 5, 4])), isFalse);
      expect(_restPause().isFull(_parts([15, 5, 5, 5])), isFalse);
      expect(_restPause().isFull(_parts([14, 5, 5, 5, 5])), isFalse);
    });

    test('drop set: liczy się pełny ciężar, a zrzuty tylko mają być', () {
      expect(_dropSet().isFull(_parts([10, 6, 4])), isTrue);
      expect(_dropSet().isFull(_parts([9, 8, 8])), isFalse);
      expect(_dropSet().isFull(_parts([10, 6])), isFalse);
    });

    test('AMRAP na czas nie ma górnej granicy', () {
      final result = SetResult(measure: Measure.reps, value: 100);
      expect(TimedAmrap(_halfMinute).isFull(result), isFalse);
    });

    test('powtórzenia na czas i EMOM', () {
      expect(
        _timedReps().isFull(_parts([6, 6, 6], measure: Measure.seconds)),
        isTrue,
      );
      expect(
        _timedReps().isFull(_parts([6, 6, 5], measure: Measure.seconds)),
        isFalse,
      );
      expect(_emom(rounds: 3).isFull(_parts([3, 3, 3])), isTrue);
      expect(_emom(rounds: 3).isFull(_parts([3, 3])), isFalse);
    });
  });

  group('Połowa pracy w lżejszym tygodniu', () {
    test('każda technika zachowuje swój charakter', () {
      expect(_cluster([2, 2, 2]).halved, _cluster([2, 2]));
      expect(_cluster([3, 2, 2, 1, 1, 1]).halved, _cluster([3, 2, 2]));
      expect(_restPause(miniSets: 5).halved, _restPause(miniSets: 3));
      expect(_dropSet(drops: 3).halved, _dropSet(drops: 2));
      expect(_timedReps(count: 5).halved, _timedReps(count: 3));
      expect(
        TimedAmrap(const Duration(seconds: 90)).halved,
        TimedAmrap(const Duration(seconds: 45)),
      );
      expect(_emom(rounds: 10).halved, _emom(rounds: 5));
    });

    test('najkrótszych serii nie da się skrócić poniżej granicy', () {
      expect(_cluster([2, 2]).halved, _cluster([2, 2]));
      expect(_dropSet(drops: 1).halved, _dropSet(drops: 1));
      expect(_emom(rounds: 2).halved, _emom(rounds: 2));
      expect(
        TimedAmrap(const Duration(seconds: 5)).halved,
        TimedAmrap(const Duration(seconds: 5)),
      );
    });
  });

  group('Zegar', () {
    test('powtórzenia na czas odlicza do górnej granicy, z przerwami', () {
      expect(_steps(_timedReps(pause: _tenSeconds), _tenSeconds), [
        ('warmUp', 10),
        ('work', 6),
        ('recovery', 10),
        ('work', 6),
        ('recovery', 10),
        ('work', 6),
      ]);
    });

    test('bez przerw i przygotowania zostają same powtórzenia', () {
      expect(_steps(_timedReps(count: 2), Duration.zero), [
        ('work', 6),
        ('work', 6),
      ]);
      expect(_steps(_timedReps(count: 1, pause: _tenSeconds), Duration.zero), [
        ('work', 6),
      ]);
    });

    test('EMOM to same rundy, bo odpoczynek jest w ich końcówce', () {
      expect(_steps(_emom(rounds: 3), _tenSeconds), [
        ('warmUp', 10),
        ('work', 60),
        ('work', 60),
        ('work', 60),
      ]);
    });
  });

  group('Drop set', () {
    test('każdy zrzut liczy się z poprzedniego ciężaru', () {
      // 40 → 32 → 25,6, zaokrąglone do skoku 2,5 kg.
      expect(_dropSet().weightsFrom(40, stepKg: 2.5), [40, 32.5, 25]);
      expect(_dropSet().weightsFrom(40, stepKg: 1), [40, 32, 26]);
    });

    test('zrzut jest lżejszy co najmniej o jeden skok', () {
      final light = _dropSet(reduction: 0.05);
      expect(light.weightsFrom(20, stepKg: 2.5), [20, 17.5, 15]);
      expect(light.weightsFrom(2.5, stepKg: 2.5), [2.5, 0, 0]);
    });

    test('z masą ciała ułamek liczy się od całości', () {
      // 80 + 20 = 100 kg; o 20% mniej to 80, czyli samo ciało.
      expect(_dropSet().weightsFrom(20, stepKg: 2.5, bodyKg: 80), [20, 0, 0]);
      expect(
        _dropSet(
          drops: 1,
          reduction: 0.1,
        ).weightsFrom(40, stepKg: 2.5, bodyKg: 80),
        [40, 27.5],
      );
    });
  });

  group('Nazwy części', () {
    test('mówią, co właśnie się robi', () {
      expect(_cluster().partName(1), 'Mini-seria 2');
      expect(_cluster([3, 2]).partGoal(1), '2 powt.');
      expect(_restPause().partName(0), 'Pierwsza część');
      expect(_restPause().partGoal(0), '12–15 powt.');
      expect(_restPause().partName(1), 'Mini-seria 1');
      expect(_restPause().partGoal(1), '3–5 powt.');
      expect(_dropSet().partName(0), 'Pełny ciężar');
      expect(_dropSet().partName(2), 'Zrzut 2');
      expect(_timedReps().partName(0), 'Powtórzenie 1');
      expect(_timedReps().partGoal, '4–6 s');
      expect(_emom().partName(4), 'Runda 5');
      expect(_emom().partGoal, '3 powt.');
    });
  });

  test('techniki z tymi samymi liczbami są równe, a z innymi nie', () {
    final techniques = <Technique>[
      _cluster(),
      _cluster([2, 2]),
      Cluster(reps: [2, 2, 2], pause: _tenSeconds),
      _restPause(),
      _restPause(miniSets: 3),
      _dropSet(),
      _dropSet(reduction: 0.25),
      _timedReps(),
      _timedReps(pause: _tenSeconds),
      TimedAmrap(_halfMinute),
      TimedAmrap(_tenSeconds),
      _emom(),
      _emom(rounds: 9),
    ];
    for (final (index, technique) in techniques.indexed) {
      for (final (other, second) in techniques.indexed) {
        expect(technique == second, index == other, reason: '$index i $other');
      }
    }
    expect(_cluster(), _cluster());
    expect(_cluster().hashCode, _cluster().hashCode);
    expect({_emom(), _emom()}, hasLength(1));
  });

  group('Zapis w kreatorze', () {
    test('mini-serie klastra', () {
      expect(parseMiniSets('2-2-2'), [2, 2, 2]);
      expect(parseMiniSets(' 3 + 2 + 1 '), [3, 2, 1]);
      expect(parseMiniSets('3, 2, 1'), [3, 2, 1]);
      expect(parseMiniSets('2 2 2'), [2, 2, 2]);
      expect(parseMiniSets('5 x 1'), [1, 1, 1, 1, 1]);
      expect(parseMiniSets('3×2'), [2, 2, 2]);
      expect(() => parseMiniSets(''), _throwsInvalid);
      expect(() => parseMiniSets('dwa'), _throwsInvalid);
      expect(() => parseMiniSets('2-2-'), _throwsInvalid);
      expect(() => parseMiniSets('3 x 2-3'), _throwsInvalid);
    });

    test('powtórzony zakres, także z sekundami', () {
      expect(parseRepeated('4 x 3-5'), (count: 4, range: IntRange(3, 5)));
      expect(parseRepeated('3x4–6 s'), (count: 3, range: IntRange(4, 6)));
      expect(parseRepeated('3 X 5 sek.'), (
        count: 3,
        range: IntRange.exactly(5),
      ));
      expect(() => parseRepeated('4-6'), _throwsInvalid);
      expect(() => parseRepeated('x 4-6'), _throwsInvalid);
      expect(() => parseRepeated('3 x '), _throwsInvalid);
    });

    test('sekundy, procenty i liczby całkowite', () {
      expect(parseSeconds('45'), const Duration(seconds: 45));
      expect(parseSeconds('1 min'), const Duration(minutes: 1));
      expect(() => parseSeconds('chwila'), _throwsInvalid);
      expect(parsePercent('20'), 0.2);
      expect(parsePercent('12,5 %'), 0.125);
      expect(parsePercent('12.5%'), 0.125);
      expect(() => parsePercent('dużo'), _throwsInvalid);
      expect(parseWhole(' 10 '), 10);
      expect(() => parseWhole('2,5'), _throwsInvalid);
    });
  });
}
