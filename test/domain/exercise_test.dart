import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/tempo.dart';

void main() {
  final press = StrengthExercise(
    name: 'Overhead Press',
    reps: IntRange.parse('8-10'),
    tempo: Tempo.parse('20x1'),
    sets: 3,
    tracksWeight: true,
    reserveTargets: const [2, 2, 1],
  );
  final plank = TimedExercise(
    name: 'Plank',
    duration: const Duration(seconds: 20),
    sets: 2,
  );
  final carry = DistanceExercise(
    name: 'Suitcase Carry',
    lengths: IntRange(2, 3),
    lengthMeters: 10,
    movement: 'Normal walk pace',
    perSide: true,
    reserveTargets: const [1],
  );

  test('każdy rodzaj ćwiczenia sam opisuje cel serii', () {
    final List<Exercise> exercises = [press, plank, carry];
    expect(exercises.map((exercise) => exercise.target), [
      '8–10 powt.',
      '20 s',
      '2–3 długości (20–30 m) na stronę',
    ]);
  });

  test('każdy rodzaj ćwiczenia wybiera swój pomiar i wartość startową', () {
    expect(press.measure, Measure.reps);
    expect(press.suggestedValue, 8);
    expect(plank.measure, Measure.seconds);
    expect(plank.suggestedValue, 20);
    expect(carry.measure, Measure.lengths);
    expect(carry.suggestedValue, 2);
  });

  test('tylko ćwiczenie na czas ma odliczanie', () {
    expect(plank.countdown, const Duration(seconds: 20));
    expect(press.countdown, isNull);
    expect(carry.countdown, isNull);
  });

  test('tempo siłowe ma objaśnienie, a sposób ruchu go nie potrzebuje', () {
    expect(press.pace, '20x1');
    expect(press.paceDescription, contains('Faza ekscentryczna: 2 s'));
    expect(carry.pace, 'Normal walk pace');
    expect(carry.paceDescription, isNull);
    expect(plank.pace, isNull);
  });

  test('odmienia pojedynczą długość', () {
    final walk = DistanceExercise(
      name: 'Walk',
      lengths: IntRange.exactly(1),
      lengthMeters: 10,
    );
    expect(walk.target, '1 długość (10 m)');
  });

  group('docelowy RIR', () {
    test('może być inny dla każdej serii', () {
      expect([for (var i = 0; i < 3; i++) press.reserveForSet(i)], [2, 2, 1]);
    });

    test('poza zakresem serii nie ma wartości', () {
      expect(press.reserveForSet(3), isNull);
      expect(press.reserveForSet(-1), isNull);
    });

    test('jedna wartość obowiązuje we wszystkich seriach', () {
      expect(carry.reserveForSet(0), 1);
    });

    test('brak wartości oznacza brak celu', () {
      expect(plank.reserveForSet(0), isNull);
    });
  });

  group('AMRAP i izolacja', () {
    StrengthExercise press({
      int sets = 3,
      List<int> reserve = const [2, 2, 0],
      Set<int> amrap = const {2},
      bool isolation = false,
    }) => StrengthExercise(
      name: 'Bench Press',
      reps: IntRange(5, 5),
      sets: sets,
      reserveTargets: reserve,
      amrapSets: amrap,
      isIsolation: isolation,
    );

    test('zapis RIR pokazuje „A” w serii do upadku', () {
      final exercise = press();
      expect(exercise.reserveText, '2-2-A');
      expect(exercise.isAmrapSet(2), isTrue);
      expect(exercise.isAmrapSet(1), isFalse);
      expect(exercise.hasAmrap, isTrue);
      expect(press(reserve: [0], amrap: {0}).isAmrapSet(1), isTrue);
    });

    test('jedna seria do upadku bez zakresu to „maks. powt.”', () {
      StrengthExercise single(IntRange reps) => StrengthExercise(
        name: 'Pull-up',
        reps: reps,
        reserveTargets: const [0],
        amrapSets: const {0},
      );
      expect(single(IntRange.exactly(1)).goal, 'maks. powt.');
      expect(single(IntRange(9, 13)).goal, '9–13 powt.');
      expect(
        StrengthExercise(name: 'Squat', reps: IntRange.exactly(1)).goal,
        '1 powt.',
      );
    });

    test('seria do upadku musi mieć RIR 0 i istnieć w planie', () {
      expect(
        () => press(reserve: [2, 2, 1]),
        throwsA(isA<ValidationException>()),
      );
      expect(() => press(amrap: {3}), throwsA(isA<ValidationException>()));
    });

    test('kopia zmienia serie i RIR, a zachowuje izolację i blok', () {
      final copy = press(isolation: true)
          .withGroup('A')
          .copyWith(sets: 2, reserveTargets: [4, 3], amrapSets: {});
      expect(copy.sets, 2);
      expect(copy.reserveTargets, [4, 3]);
      expect(copy.hasAmrap, isFalse);
      expect(copy.isIsolation, isTrue);
      expect(copy.group, 'A');
      expect(copy.withGroup(null).group, isNull);
    });
  });

  group('sprawdzanie wyniku', () {
    test('przyjmuje wynik właściwego rodzaju', () {
      press.checkResult(
        SetResult(measure: Measure.reps, value: 8, weightKg: 40),
      );
      plank.checkResult(SetResult(measure: Measure.seconds, value: 20));
    });

    test('odrzuca wynik innego rodzaju', () {
      expect(
        () => press.checkResult(SetResult(measure: Measure.seconds, value: 20)),
        throwsA(isA<ValidationException>()),
      );
    });

    test('odrzuca ciężar w ćwiczeniu bez obciążenia', () {
      expect(
        () => plank.checkResult(
          SetResult(measure: Measure.seconds, value: 20, weightKg: 5),
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('nie da się utworzyć błędnego ćwiczenia', () {
    StrengthExercise build({
      String name = 'Squat',
      int sets = 3,
      Duration rest = Duration.zero,
      List<int> reserve = const [],
    }) => StrengthExercise(
      name: name,
      reps: IntRange.exactly(5),
      sets: sets,
      rest: rest,
      reserveTargets: reserve,
    );

    final invalid = {
      'pusta nazwa': () => build(name: '  '),
      'zero serii': () => build(sets: 0),
      'ujemna przerwa': () => build(rest: const Duration(seconds: -1)),
      'ujemny RIR': () => build(reserve: const [-1]),
      'inna liczba RIR niż serii': () => build(reserve: const [2, 1]),
      'przerwa między stronami w ćwiczeniu obustronnym': () => TimedExercise(
        name: 'Plank',
        duration: const Duration(seconds: 20),
        sideRest: const Duration(seconds: 30),
      ),
      'strona początkowa w ćwiczeniu obustronnym': () => StrengthExercise(
        name: 'Squat',
        reps: IntRange.exactly(5),
        startSide: Side.left,
      ),
      'serie rozgrzewkowe bez ciężaru': () => StrengthExercise(
        name: 'Push-up',
        reps: IntRange.exactly(5),
        rampUp: RampUp.parse('4 BW'),
      ),
      'zerowy skok ciężaru': () => StrengthExercise(
        name: 'Squat',
        reps: IntRange.exactly(5),
        tracksWeight: true,
        weightStepKg: 0,
      ),
      'zerowy czas': () =>
          TimedExercise(name: 'Plank', duration: Duration.zero),
      'zerowa długość toru': () => DistanceExercise(
        name: 'Walk',
        lengths: IntRange.exactly(1),
        lengthMeters: 0,
      ),
    };
    invalid.forEach((name, create) {
      test(name, () => expect(create, throwsA(isA<ValidationException>())));
    });
  });

  test('ten sam zapis serii to ta sama liczba serii i ten sam cel', () {
    StrengthExercise squat({int sets = 3, int max = 5, bool perSide = false}) =>
        StrengthExercise(
          name: 'Squat',
          reps: IntRange(3, max),
          sets: sets,
          perSide: perSide,
          rest: Duration(seconds: sets * 10),
        );
    // Przerwa i inne szczegóły nie mają znaczenia.
    expect(squat().hasSameSetsAs(squat()), isTrue);
    expect(squat().hasSameSetsAs(squat(sets: 4)), isFalse);
    expect(squat().hasSameSetsAs(squat(max: 6)), isFalse);
    expect(squat().hasSameSetsAs(squat(perSide: true)), isFalse);
    expect(squat().goalMax, 5);
  });

  test('wynik ćwiczenia jednostronnego musi mieć stronę', () {
    final oneSide = StrengthExercise(
      name: 'Lunge',
      reps: IntRange.exactly(8),
      perSide: true,
    );
    final both = StrengthExercise(name: 'Squat', reps: IntRange.exactly(8));
    SetResult result(Side? side) =>
        SetResult(measure: Measure.reps, value: 8, side: side);

    oneSide.checkResult(result(Side.right));
    both.checkResult(result(null));
    expect(
      () => oneSide.checkResult(result(null)),
      throwsA(isA<ValidationException>()),
    );
    expect(
      () => both.checkResult(result(Side.left)),
      throwsA(isA<ValidationException>()),
    );
  });

  test('strony mają formy do zdań i stronę przeciwną', () {
    expect(Side.left.other, Side.right);
    expect(Side.right.other, Side.left);
    expect(
      'zapisz ${Side.right.accusative} stronę, od ${Side.left.genitive}',
      'zapisz prawą stronę, od lewej',
    );
  });

  test('listy RIR nie można zmienić po utworzeniu ćwiczenia', () {
    expect(() => press.reserveTargets.add(3), throwsUnsupportedError);
  });
}
