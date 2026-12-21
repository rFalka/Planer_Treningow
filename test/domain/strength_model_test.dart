import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/progress.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_model.dart';

const _name = 'Back Squat';

StrengthExercise _squat({List<int> reserve = const [2]}) => StrengthExercise(
  name: _name,
  reps: IntRange(5, 10),
  sets: 3,
  tracksWeight: true,
  reserveTargets: reserve,
);

SetResult _set(int reps, double? kg, {int? rir}) =>
    SetResult(measure: Measure.reps, value: reps, weightKg: kg, reserve: rir);

CompletedWorkout _workout(
  DateTime day,
  List<SetResult> results, {
  Exercise? exercise,
  double? bodyWeightKg,
}) => CompletedWorkout(
  workoutName: 'Nogi',
  startedAt: day,
  finishedAt: day.add(const Duration(hours: 1)),
  bodyWeightKg: bodyWeightKg,
  logs: [
    ExerciseLog(exerciseName: _name, results: results, exercise: exercise),
  ],
);

ExerciseSummary _summary(List<CompletedWorkout> workouts) =>
    TrainingHistory(workouts).exerciseNamed(_name)!;

final _start = DateTime(2026, 10, 5, 18);

/// Ciężar, przy którym osoba o 1RM [oneRepMax] i krzywej [k] robi dokładnie
/// [toFailure] powtórzeń do upadku.
double _loadFor(double oneRepMax, int toFailure, {double k = 24}) =>
    oneRepMax / (1 + (toFailure - 1) / k);

/// Treningi co 3–4 dni na zmianę: 5 powt. z RIR 1 i 10 powt. z RIR 1,
/// z ciężarami dokładnie z krzywej o k = 24 i stałym 1RM.
List<StrengthSample> _mixedBlock({int sessions = 16, double oneRepMax = 120}) =>
    [
      for (var index = 0; index < sessions; index++)
        StrengthSample(
          date: _start.add(Duration(days: index * 7 ~/ 2)),
          loadKg: _loadFor(oneRepMax, index.isEven ? 6 : 11),
          reps: index.isEven ? 5 : 10,
          reportedReserve: 1,
        ),
    ];

void main() {
  group('reprezentatywna seria treningu', () {
    test('to seria z najwyższym szacunkiem Epleya', () {
      final summary = _summary([
        _workout(_start, [
          _set(10, 80, rir: 1),
          _set(5, 100, rir: 1),
          _set(5, 100, rir: 0),
        ], exercise: _squat()),
      ]);

      final sample = StrengthSample.of(summary.latest)!;

      expect(sample.loadKg, 100);
      expect(sample.reps, 5);
      expect(sample.reportedReserve, 1);
      expect(sample.source, ReserveSource.reported);
    });

    test('bez wpisanego RIR bierze RIR z planu, a bez planu nic', () {
      final planned = StrengthSample.of(
        _summary([
          _workout(_start, [_set(8, 90)], exercise: _squat(reserve: [3])),
        ]).latest,
      )!;
      final unknown = StrengthSample.of(
        _summary([
          _workout(_start, [_set(8, 90)]),
        ]).latest,
      )!;

      expect(planned.source, ReserveSource.planned);
      expect(planned.plannedReserve, 3);
      expect(unknown.source, ReserveSource.unknown);
    });

    test('w ćwiczeniu z masą ciała liczy masę ciała z obciążeniem', () {
      final pullUp = StrengthExercise(
        name: _name,
        reps: IntRange(3, 5),
        sets: 3,
        tracksWeight: true,
        usesBodyweight: true,
      );
      final sample = StrengthSample.of(
        _summary([
          _workout(
            _start,
            [_set(5, 20, rir: 2)],
            exercise: pullUp,
            bodyWeightKg: 80,
          ),
        ]).latest,
      )!;

      expect(sample.loadKg, 100);
    });

    test('seria do upadku ma pierwszeństwo i jest dokładna', () {
      final summary = _summary([
        _workout(_start, [
          _set(5, 100, rir: 1),
          _set(5, 100, rir: 1),
          SetResult(
            measure: Measure.reps,
            value: 7,
            weightKg: 90,
            toFailure: true,
          ),
        ], exercise: _squat()),
      ]);

      final sample = StrengthSample.of(summary.latest)!;

      expect(sample.loadKg, 90);
      expect(sample.reps, 7);
      expect(sample.toFailure, isTrue);
      expect(sample.source, ReserveSource.exact);
    });

    test('pomija treningi bez ciężaru i bez serii powtórzeń', () {
      final summary = _summary([
        _workout(_start, [_set(12, null, rir: 2)]),
        _workout(_start.add(const Duration(days: 3)), [
          SetResult(measure: Measure.seconds, value: 40, weightKg: 20),
        ]),
        _workout(_start.add(const Duration(days: 7)), [_set(8, 60, rir: 2)]),
      ]);

      final samples = StrengthSample.fromSummary(summary);

      expect(samples, hasLength(1));
      expect(samples.single.loadKg, 60);
    });
  });

  group('siła z jednej serii', () {
    test('odwraca krzywą: z tego 1RM wychodzą te same powtórzenia', () {
      const curve = StrengthState(oneRepMaxKg: 1, k: 30, reserveCorrection: 1);
      final state = StrengthState.fromSet(100, 8, reserve: 2, curve: curve);

      expect(state.reportedRepsAt(100), closeTo(10, 1e-9));
      expect(state.repsToFailureAt(100), closeTo(11, 1e-9));
      expect(state.loadFor(8, 2), closeTo(100, 1e-9));
    });

    test('seria do upadku nie dostaje poprawki RIR', () {
      const curve = StrengthState(oneRepMaxKg: 1, k: 30, reserveCorrection: 1);
      final state = StrengthState.fromSet(100, 8, reserve: null, curve: curve);

      expect(state.repsToFailureAt(100), closeTo(8, 1e-9));
    });
  });

  group('model klasyczny', () {
    test('daje to samo co dotychczasowy szacunek z najlepszej serii', () {
      final summary = _summary([
        _workout(_start, [_set(5, 100, rir: 1), _set(10, 80, rir: 1)]),
      ]);

      final estimate = const ClassicModel()
          .estimates(StrengthSample.fromSummary(summary))
          .single;

      expect(estimate.kilograms, summary.latest.estimatedOneRepMaxKg);
      expect(estimate.hasRange, isFalse);
    });

    test('przewiduje powtórzenia odwrotnym wzorem Epleya', () {
      final before = [
        StrengthSample(date: _start, loadKg: 100, reps: 5, reportedReserve: 1),
      ];
      final next = StrengthSample(
        date: _start.add(const Duration(days: 3)),
        loadKg: 80,
        reps: 10,
        reportedReserve: 1,
      );

      final state = const ClassicModel().stateAt(before, next.date)!;

      // 1RM = 100 × 1,2 = 120, a 30 × (120 / 80 − 1) = 15.
      expect(state.oneRepMaxKg, 120);
      expect(state.reportedRepsAt(next.loadKg), 15);
      expect(state.loadFor(14, 1), 80);
    });
  });

  test('stan eksperymentalny liczy ciężar i powtórzenia z poprawką RIR', () {
    const state = StrengthState(
      oneRepMaxKg: 121.4,
      k: 23.3,
      reserveCorrection: 1,
    );

    final load = state.loadFor(8, 1);

    // 8 powt. + RIR 1 + poprawka 1 = 10 do upadku.
    expect(load, closeTo(121.4 / (1 + 9 / 23.3), 1e-9));
    expect(state.reportedRepsAt(load), closeTo(9, 1e-9));
  });

  group('krzywa w modelu eksperymentalnym', () {
    const model = ExperimentalModel(reserveCorrection: 0);

    test('bez treningów o różnych ciężarach zostaje wartość startowa', () {
      final samples = [
        for (var index = 0; index < 4; index++)
          StrengthSample(
            date: _start.add(Duration(days: index * 3)),
            loadKg: 100,
            reps: 5 + index % 2,
            reportedReserve: 2,
          ),
      ];

      final curve = model.curveOf(samples);

      expect(curve.k, ExperimentalModel.startK);
      expect(curve.pairs, 0);
      expect(curve.isPersonal, isFalse);
    });

    test('para z dokumentu przesuwa k od 36 w stronę 23,3', () {
      final curve = model.curveOf([
        StrengthSample(date: _start, loadKg: 100, reps: 5, reportedReserve: 1),
        StrengthSample(
          date: _start.add(const Duration(days: 4)),
          loadKg: 85,
          reps: 10,
          reportedReserve: 1,
        ),
      ]);

      expect(curve.pairs, 1);
      expect(curve.k, lessThan(ExperimentalModel.startK));
      expect(curve.k, greaterThan(23.3));
    });

    test('pomija pary odległe o ponad 10 dni', () {
      final curve = model.curveOf([
        StrengthSample(date: _start, loadKg: 100, reps: 5, reportedReserve: 1),
        StrengthSample(
          date: _start.add(const Duration(days: 11)),
          loadKg: 85,
          reps: 10,
          reportedReserve: 1,
        ),
      ]);

      expect(curve.pairs, 0);
    });

    test('z wielu treningów odtwarza osobiste k', () {
      final curve = model.curveOf(_mixedBlock());

      expect(curve.isPersonal, isTrue);
      expect(curve.k, closeTo(24, 3));
    });
  });

  group('szacunek eksperymentalny', () {
    const model = ExperimentalModel(reserveCorrection: 0);

    test('przy stałej sile zbliża się do prawdziwego 1RM', () {
      final analysis = model.analyze(_mixedBlock())!;

      expect(analysis.latest.kilograms, closeTo(120, 2.4));
      expect(analysis.latest.lowKg, lessThan(analysis.latest.kilograms));
      expect(analysis.latest.highKg, greaterThan(analysis.latest.kilograms));
      expect(analysis.estimates, hasLength(16));
    });

    test('śledzi wzrost siły z opóźnieniem do ok. 5%', () {
      // 1RM rośnie o 0,5 kg na trening, czyli ok. 1% na tydzień.
      final growing = [
        for (var index = 0; index < 16; index++)
          StrengthSample(
            date: _start.add(Duration(days: index * 7 ~/ 2)),
            loadKg: _loadFor(100 + index * 0.5, index.isEven ? 6 : 11),
            reps: index.isEven ? 5 : 10,
            reportedReserve: 1,
          ),
      ];

      final estimates = model.analyze(growing)!.estimates;

      expect(estimates.last.kilograms, greaterThan(estimates.first.kilograms));
      expect(estimates.last.kilograms, closeTo(107.5, 107.5 * 0.05));
    });

    test('po długiej przerwie przedział jest szerszy', () {
      List<StrengthSample> withGap(int days) => [
        ..._mixedBlock(sessions: 8),
        StrengthSample(
          date: _start.add(Duration(days: 28 + days)),
          loadKg: _loadFor(120, 6),
          reps: 5,
          reportedReserve: 1,
        ),
      ];
      double width(OneRepMaxEstimate estimate) =>
          estimate.highKg! - estimate.lowKg!;

      final short = model.analyze(withGap(3))!.latest;
      final long = model.analyze(withGap(60))!.latest;

      expect(width(long), greaterThan(width(short)));
    });

    test('poprawka RIR podnosi szacunek', () {
      final samples = _mixedBlock();

      final without = model.analyze(samples)!.latest.kilograms;
      final withCorrection = const ExperimentalModel(reserveCorrection: 1)
          .analyze(samples)!
          .latest
          .kilograms;

      expect(withCorrection, greaterThan(without));
    });

    test('ocenia jakość po długości ostatnich serii', () {
      List<StrengthSample> block(int reps) => [
        for (var index = 0; index < 4; index++)
          StrengthSample(
            date: _start.add(Duration(days: index * 3)),
            loadKg: 80,
            reps: reps,
            reportedReserve: 0,
          ),
      ];

      expect(model.analyze(block(5))!.quality, EstimateQuality.heavy);
      expect(model.analyze(block(10))!.quality, EstimateQuality.moderate);
      expect(model.analyze(block(15))!.quality, EstimateQuality.light);
    });

    test('bez treningów nie ma szacunku', () {
      expect(model.analyze(const []), isNull);
      expect(model.estimates(const []), isEmpty);
    });
  });

  group('porównanie trafności', () {
    test(
      'na danych z osobistą krzywą model eksperymentalny myli się mniej',
      () {
        final comparison = ModelComparison.of(
          _mixedBlock(),
          experimental: const ExperimentalModel(reserveCorrection: 0),
        )!;

        expect(comparison.count, 15);
        expect(
          comparison.experimentalErrorReps,
          lessThan(comparison.classicErrorReps),
        );
      },
    );

    test('liczy tylko treningi z wpisanym RIR', () {
      final samples = [
        for (final (index, sample) in _mixedBlock(sessions: 6).indexed)
          index.isOdd
              ? StrengthSample(
                  date: sample.date,
                  loadKg: sample.loadKg,
                  reps: sample.reps,
                  plannedReserve: 1,
                )
              : sample,
      ];

      final comparison = ModelComparison.measure(
        samples,
        experimental: const ExperimentalModel(),
      );

      expect(comparison.count, 2);
    });

    test('przy zbyt małej liczbie porównań nie daje wyniku', () {
      expect(
        ModelComparison.of(
          _mixedBlock(sessions: 3),
          experimental: const ExperimentalModel(),
        ),
        isNull,
      );
    });

    test('łączy ćwiczenia średnią ważoną liczbą porównań', () {
      final combined = ModelComparison.combine([
        const ModelComparison(
          count: 1,
          classicErrorReps: 4,
          experimentalErrorReps: 1,
        ),
        const ModelComparison(
          count: 3,
          classicErrorReps: 2,
          experimentalErrorReps: 1,
        ),
      ])!;

      expect(combined.count, 4);
      expect(combined.classicErrorReps, 2.5);
      expect(combined.experimentalErrorReps, 1);
    });
  });
}
