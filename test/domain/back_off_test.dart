import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/json_fields.dart';
import 'package:planer_treningow/data/plan_json.dart';
import 'package:planer_treningow/domain/set_pattern/set_pattern.dart';
import 'package:planer_treningow/domain/comeback.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/lighter_week.dart';
import 'package:planer_treningow/domain/plan_notation.dart';
import 'package:planer_treningow/domain/progress.dart';
import 'package:planer_treningow/domain/progression.dart';
import 'package:planer_treningow/domain/set_correction.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/side_sets.dart';
import 'package:planer_treningow/domain/strength_model.dart';
import 'package:planer_treningow/domain/taper.dart';
import 'package:planer_treningow/domain/week_change.dart';

final _today = DateTime(2026, 12, 23, 18);
final _throwsInvalid = throwsA(isA<ValidationException>());

/// 1 × 3–5 powt., a potem 3 × 6–8 powt. o 12% lżej.
StrengthExercise _bench({
  int sets = 4,
  int topSets = 1,
  IntRange? reps,
  IntRange? lighterReps,
  double reduction = 0.12,
  List<int> reserve = const [1, 3, 3, 3],
  Set<int> amrap = const {},
  bool perSide = false,
  SideSets? sideSets,
  bool tracksWeight = true,
  bool usesBodyweight = false,
  List<WeekChange> changes = const [],
}) => StrengthExercise(
  name: 'Bench Press',
  reps: reps ?? IntRange(3, 5),
  sets: sets,
  sideSets: sideSets,
  perSide: perSide,
  tracksWeight: tracksWeight,
  usesBodyweight: usesBodyweight,
  reserveTargets: reserve,
  amrapSets: amrap,
  pattern: BackOff(
    topSets: topSets,
    reps: lighterReps ?? IntRange(6, 8),
    reduction: reduction,
  ),
  changes: changes,
);

SetResult _set(int reps, double? kg, int? rir, {Side? side}) => SetResult(
  measure: Measure.reps,
  value: reps,
  weightKg: kg,
  reserve: rir,
  side: side,
);

CompletedWorkout _done(int daysAgo, Exercise planned, List<SetResult> results) {
  final day = _today.subtract(Duration(days: daysAgo));
  return CompletedWorkout(
    workoutName: 'A',
    startedAt: day,
    finishedAt: day.add(const Duration(hours: 1)),
    logs: [
      ExerciseLog(
        exerciseName: planned.name,
        exercise: planned,
        results: results,
      ),
    ],
  );
}

PreviousPerformance _previous(
  Exercise exercise,
  List<CompletedWorkout> workouts,
) =>
    const ProgressionAdvisor(ClassicModel())
        .previousFor(TrainingHistory(workouts), exercise, today: _today)!;

void main() {
  group('Zapis', () {
    test('serie ciężkie i lżejsze stoją obok siebie', () {
      expect(_bench().prescription, '1 × 3–5 powt. + 3 × 6–8 powt. −12%');
      expect(
        _bench(topSets: 2, reserve: const []).prescription,
        '2 × 3–5 powt. + 2 × 6–8 powt. −12%',
      );
      expect(
        _bench(perSide: true).prescription,
        '1 × 3–5 powt. + 3 × 6–8 powt. −12% na stronę',
      );
      expect(_bench().techniqueName, 'Top set + back-off');
      expect(_bench().explanations.single.text, _bench().pattern!.rules);
    });

    test('układ ma tyle serii, ile ćwiczenie', () {
      final pattern = _bench(topSets: 2).pattern!;
      List<SetPlace> places(int sets) => [
        for (final entry in pattern.layout(sets, IntRange(3, 5))) entry.place,
      ];
      const top = SetPlace.top, after = SetPlace.after;
      expect(places(4), [top, top, after, after]);
      // Z dwóch serii jedna zostaje lżejsza.
      expect(places(2), [top, after]);
      expect(places(1), [top]);
    });

    test('każda seria zna swój cel', () {
      final bench = _bench();
      expect([0, 1, 3].map(bench.targetFor), [
        '3–5 powt.',
        '6–8 powt.',
        '6–8 powt.',
      ]);
      expect([0, 1].map(bench.suggestedValueFor), [3, 6]);
      expect([0, 1].map(bench.setLabel), ['top set', 'back-off']);
      expect(bench.leadingResults, 1);
      expect(_bench(topSets: 2, perSide: true).leadingResults, 4);
    });

    test('odrzuca liczby bez sensu', () {
      expect(() => _bench(reduction: 0.01), _throwsInvalid);
      expect(() => _bench(reduction: 0.7), _throwsInvalid);
      // Same granice są jeszcze w porządku.
      for (final reduction in const [0.02, 0.6]) {
        expect(
          _bench(reduction: reduction).shareFor(1),
          closeTo(1 - reduction, 1e-9),
        );
      }
      expect(() => _bench(topSets: 0), _throwsInvalid);
      expect(() => _bench(tracksWeight: false), _throwsInvalid);
      expect(
        () => _bench(
          perSide: true,
          sideSets: SideSets(left: 3, right: 4),
          reserve: const [2],
        ),
        _throwsInvalid,
      );
    });

    test('RIR z dwóch liczb rozpisuje się na wszystkie serie', () {
      ReservePlan spread(String text, {int topSets = 1, int sets = 4}) =>
          spreadReserve(parseReservePlan(text), topSets: topSets, sets: sets);
      expect(spread('1-3').targets, [1, 3, 3, 3]);
      expect(spread('1-3', topSets: 2).targets, [1, 1, 3, 3]);
      expect(spread('A-3').targets, [0, 3, 3, 3]);
      expect(spread('A-3').amrap, {0});
      expect(spread('1-A').amrap, {1, 2, 3});
      expect(spread('2').targets, [2]);
      expect(spread('1-3-3-2').targets, [1, 3, 3, 2]);
      expect(spread('1-3', sets: 2).targets, [1, 3]);
    });
  });

  group('Ciężar lżejszych serii', () {
    test('liczy się z najcięższej serii tego dnia', () {
      final bench = _bench(topSets: 2, reserve: const []);
      expect(bench.loadAfter([], 0), isNull);
      expect(bench.loadAfter([_set(4, 100, 1)], 1), isNull);
      // 102,5 − 12% = 90,2, do skoku 2,5 kg.
      expect(bench.loadAfter([_set(4, 100, 1), _set(3, 102.5, 0)], 2), 90);
    });

    test('po zmianie w trakcie zostaje ciężar wpisany przez ćwiczącego', () {
      expect(_bench().loadAfter([_set(4, 100, 1), _set(8, 80, 3)], 2), 80);
    });

    test('każda strona ma ciężar ze swojej ciężkiej serii', () {
      final bench = _bench(perSide: true, reduction: 0.2);
      final top = [
        _set(4, 30, 1, side: Side.left),
        _set(4, 40, 1, side: Side.right),
      ];
      expect(bench.loadAfter(top, 1, side: Side.left), 25);
      expect(bench.loadAfter(top, 1, side: Side.right), 32.5);
    });

    test('z masą ciała procent liczy się od całości', () {
      final pullUp = _bench(usesBodyweight: true, reduction: 0.1);
      // 80 + 40 = 120 kg, o 10% mniej to 108, czyli 28 kg obciążenia.
      expect(pullUp.loadAfter([_set(4, 40, 1)], 1, bodyWeightKg: 80), 27.5);
    });

    test('nie da się policzyć bez ciężaru ciężkiej serii', () {
      expect(_bench().loadAfter([_set(4, null, 1)], 1), isNull);
    });

    test('zwykłe ćwiczenie ma ciężar z poprzedniego razu', () {
      final plain = StrengthExercise(
        name: 'Row',
        reps: IntRange(8, 10),
        tracksWeight: true,
      );
      expect(plain.loadAfter([_set(8, 60, 2)], 1), isNull);
      expect(plain.setLabel(0), isNull);
    });

    test('opis ciężaru pojawia się raz, przy pierwszej lżejszej serii', () {
      expect(
        _bench().derivedLoadNote(1, 87.5),
        '12% lżej niż najcięższa dzisiejsza seria: 87,5 kg',
      );
      expect(_bench().derivedLoadNote(2, 87.5), isNull);
    });
  });

  group('Progresja', () {
    test('zależy tylko od ciężkiej serii', () {
      final workouts = [
        _done(7, _bench(), [
          _set(5, 100, 1),
          _set(6, 87.5, 1),
          _set(5, 87.5, 0),
        ]),
      ];
      final advice = _previous(_bench(), workouts).advice!;
      expect(advice.kind, AdviceKind.increase);
      expect(advice.note, '+2,5 kg: poprzednio top set na górze zakresu');
      // Bez asystenta skok wynika z tej samej zasady.
      expect(
        TrainingHistory(workouts).previousFor(_bench())!.weightIncreaseKg,
        2.5,
      );
    });

    test('ciężka seria poniżej górnej granicy zostawia ciężar', () {
      final previous = _previous(_bench(), [
        _done(7, _bench(), [
          _set(4, 100, 1),
          for (var set = 0; set < 3; set++) _set(8, 87.5, 3),
        ]),
      ]);
      expect(previous.advice!.kind, AdviceKind.addReps);
    });

    test('słabe lżejsze serie nie obniżają ciężaru', () {
      final weak = [
        for (final days in [14, 7])
          _done(days, _bench(), [
            _set(4, 100, 1),
            for (var set = 0; set < 3; set++) _set(2, 87.5, 0),
          ]),
      ];
      expect(_previous(_bench(), weak).advice!.kind, AdviceKind.addReps);
      final failed = [
        for (final days in [14, 7])
          _done(days, _bench(), [
            _set(2, 100, 0),
            for (var set = 0; set < 3; set++) _set(8, 87.5, 3),
          ]),
      ];
      expect(_previous(_bench(), failed).advice!.kind, AdviceKind.decrease);
    });

    test('porównuje się z takim samym podziałem na serie', () {
      final plain = StrengthExercise(
        name: 'Bench Press',
        reps: IntRange(3, 5),
        sets: 4,
        tracksWeight: true,
      );
      expect(_bench().hasSameGoalAs(plain), isFalse);
      expect(plain.hasSameGoalAs(_bench()), isFalse);
      expect(_bench().hasSameGoalAs(_bench(reduction: 0.15)), isTrue);
      expect(
        _bench().hasSameGoalAs(_bench(lighterReps: IntRange(8, 10))),
        isFalse,
      );
    });

    test('1RM liczy się z ciężkiej serii', () {
      final entry = TrainingHistory([
        _done(1, _bench(), [
          _set(5, 100, 1),
          for (var set = 0; set < 3; set++) _set(8, 87.5, 3),
        ]),
      ]).exerciseNamed('Bench Press')!.entries.single;
      expect(entry.countsForOneRepMax, isTrue);
      expect(StrengthSample.of(entry)!.loadKg, 100);
    });
  });

  group('Korekta w trakcie', () {
    SetCorrection? after(List<SetResult> today) => const SetCorrector().after(
      exercise: _bench(),
      today: today,
      nextSetIndex: today.length,
    );

    test('nie wtrąca się między ciężką a pierwszą lżejszą serię', () {
      expect(after([_set(3, 100, 4)]), isNull);
    });

    test('w lżejszych seriach pilnuje ich zakresu i RIR', () {
      // 8 powt. przy RIR 6 zamiast 3: za lekko.
      final heavier = after([_set(4, 100, 1), _set(8, 80, 6)])!;
      expect(heavier.weightKg, 82.5);
      // 4 powt. to poniżej 6–8, choć w ciężkiej serii byłyby w zakresie.
      final lighter = after([_set(4, 100, 1), _set(4, 90, 0)])!;
      expect(lighter.reason, 'Seria 2: 4 powt., poniżej zakresu');
      expect(lighter.weightKg, lessThan(90));
    });
  });

  group('Mniej serii', () {
    test('w lżejszym tygodniu zostaje jedna ciężka i jedna lżejsza', () {
      final lighter = LighterWeek.lighten(_bench());
      expect(lighter.prescription, '1 × 3–5 powt. + 1 × 6–8 powt. −12%');
      expect(lighter.reserveTargets, [3, 5]);
      final two = LighterWeek.lighten(
        _bench(topSets: 2, reserve: const [1, 1, 3, 3]),
      );
      expect(two.prescription, '1 × 3–5 powt. + 1 × 6–8 powt. −12%');
    });

    test('taper i powrót po przerwie też zachowują podział', () {
      expect(
        Taper.taper(_bench()).prescription,
        '1 × 3–5 powt. + 1 × 6–8 powt. −12%',
      );
      expect(
        Comeback.trimExercise(_bench()).prescription,
        '1 × 3–5 powt. + 2 × 6–8 powt. −12%',
      );
    });

    test('z jedną serią zostaje sama ciężka', () {
      final single = _bench().copyWith(sets: 1, reserveTargets: const [1]);
      expect(single.prescription, '1 × 3–5 powt.');
      expect(single.placeOf(0), SetPlace.top);
    });
  });

  group('Zmiana w kolejnym tygodniu', () {
    final harder = WeekChange(
      fromWeek: 3,
      sets: 5,
      range: IntRange(2, 3),
      pattern: BackOff(reps: IntRange(5, 6), reduction: 0.1),
      reserveTargets: const [1, 2, 2, 2, 2],
    );

    test('zmienia ciężkie i lżejsze serie', () {
      final bench = _bench(changes: [harder]);
      expect(bench.inWeek(2).prescription, _bench().prescription);
      expect(
        bench.inWeek(3).prescription,
        '1 × 2–3 powt. + 4 × 5–6 powt. −10%',
      );
      expect(
        harder.describe(),
        'serie 1 + 4, 2–3 powt., lżejsze 5–6 powt. −10%, RIR 1-2-2-2-2',
      );
      expect(harder.startingAt(4).pattern, harder.pattern);
      expect(harder.withoutSides().pattern, harder.pattern);
    });

    test('nie dokłada lżejszych serii do zwykłego ćwiczenia', () {
      expect(
        () => StrengthExercise(
          name: 'Row',
          reps: IntRange(8, 10),
          tracksWeight: true,
          changes: [harder],
        ),
        _throwsInvalid,
      );
      expect(
        () => TimedExercise(
          name: 'Plank',
          duration: const Duration(minutes: 1),
          changes: [
            WeekChange(
              fromWeek: 2,
              pattern: BackOff(reps: IntRange(5, 6), reduction: 0.1),
            ),
          ],
        ),
        _throwsInvalid,
      );
    });

    test('wraca z pliku, a kod planu wymaga aplikacji 0.3.7', () {
      final bench = _bench(topSets: 2, reserve: const [2], changes: [harder]);
      final read = exerciseFromFields(
        JsonFields.of(exerciseToJson(bench)),
      ) as StrengthExercise;
      expect(read.pattern, bench.pattern);
      expect(read.changes.single.pattern, harder.pattern);
      expect(exerciseToJson(read), exerciseToJson(bench));
      expect(codeVersionFor(bench), 3);
    });
  });
}
