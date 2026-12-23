import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/endurance_equipment.dart';
import 'package:planer_treningow/domain/endurance_progress.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/stair_machine.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/workout_variant.dart';

import '../endurance.dart';
import '../heart_rate.dart';

final _monday = DateTime(2026, 12, 21, 18);

DateTime _day(int offset) => DateTime(2026, 12, 21 + offset, 18);

EnduranceEntry _entry(
  String main, {
  EnduranceEquipment equipment = EnduranceEquipment.treadmill,
  double? output,
  double? incline,
  double? planned,
  int? stepsPerMinute,
}) => EnduranceHistory([
  enduranceWorkout(
    endurance(main, equipment: equipment, incline: planned),
    _monday,
    output: output,
    incline: incline,
    stepsPerMinute: stepsPerMinute,
  ),
]).entries.single;

void main() {
  test('czas dzieli się na intensywny i Z1–Z2', () {
    // Rozgrzewka 6 min Z2 i 2 min Z4, rozchodzenie 8 min Z1.
    final intervals = _entry('6 × 2 min, 2 min Z1');
    expect(intervals.hardTime, const Duration(minutes: 14));
    expect(intervals.easyTime, const Duration(minutes: 24));
    expect(intervals.workTime, const Duration(minutes: 12));
    final easy = _entry('40 min 70%');
    expect(easy.hardTime, const Duration(minutes: 2));
    expect(easy.easyTime, const Duration(minutes: 54));
  });

  test('dystans liczy się tylko z odcinków wysiłku', () {
    expect(_entry('6 × 2 min, 2 min', output: 12).meters, closeTo(2400, 0.01));
    expect(
      _entry(
        '4 × 1 min, 1 min',
        equipment: EnduranceEquipment.rower,
        output: 120,
      ).meters,
      closeTo(1000, 0.01),
    );
    // Dystans z planu nie potrzebuje prędkości.
    expect(_entry('6 × 800 m, 1 min').meters, 4800);
    expect(_entry('6 × 2 min, 2 min').meters, isNull);
    expect(
      _entry('20 min', equipment: EnduranceEquipment.bike, output: 200).meters,
      isNull,
    );
  });

  test('przewyższenie na bieżni wynika z nachylenia', () {
    final climb = _entry('10 × 6 min, 1 min', output: 10, incline: 10).climb()!;
    // 10 km pod górę 10% to 995 m w pionie.
    expect(climb.meters, closeTo(995, 0.5));
    expect(climb.isEstimated, isFalse);
    // Bez wpisanego nachylenia liczy się to z planu.
    expect(
      _entry('60 min', output: 10, planned: 10).climb()!.meters,
      closeTo(995, 0.5),
    );
    expect(_entry('60 min', output: 10).climb(), isNull);
    expect(_entry('60 min', planned: 10).climb(), isNull);
  });

  group('schody', () {
    EnduranceEntry stairs({double? level, int? steps}) => _entry(
      '40 min',
      equipment: EnduranceEquipment.stairs,
      output: level,
      stepsPerMinute: steps,
    );

    test('kroki z ekranu dają dokładne przewyższenie', () {
      final climb = stairs(
        level: 8,
        steps: 80,
      ).climb(fallback: StairMachine.technogymClimb)!;
      expect(climb.meters, closeTo(80 * 40 * 0.206, 0.01));
      expect(climb.isEstimated, isFalse);
    });

    test('z samego poziomu przewyższenie jest przybliżone', () {
      final climb = stairs(level: 12)
          .climb(fallback: StairMachine.technogymClimb)!;
      expect(climb.meters, closeTo(106 * 40 * 0.206, 0.01));
      expect(climb.isEstimated, isTrue);
      expect(stairs(level: 8).climb(), isNull);
      // Ta maszyna nie podaje kroków na poziomach.
      expect(stairs(level: 8).climb(fallback: StairMachine.precor), isNull);
      expect(stairs().climb(fallback: StairMachine.technogymClimb), isNull);
    });

    test('liczy się maszyna zapisana z wynikiem', () {
      final entry = EnduranceHistory([
        enduranceWorkout(
          endurance('10 min', equipment: EnduranceEquipment.stairs),
          _monday,
          stepsPerMinute: 100,
          machine: StairMachine.matrixC50,
        ),
      ]).entries.single;
      expect(
        entry.climb(fallback: StairMachine.technogymClimb)!.meters,
        closeTo(100 * 10 * 0.143, 0.01),
      );
      expect(entry.climb()!.meters, closeTo(143, 0.01));
    });

    test('tempo między poziomami liczy się proporcjonalnie', () {
      const machine = StairMachine.stairMaster;
      expect(machine.stepsPerMinuteAt(1), 24);
      expect(machine.stepsPerMinuteAt(20), 162);
      expect(machine.stepsPerMinuteAt(10.5), closeTo(93, 0.01));
      // Poza skalą zostaje skrajna wartość.
      expect(machine.stepsPerMinuteAt(0), 24);
      expect(machine.stepsPerMinuteAt(25), 162);
      for (final machine in StairMachine.values) {
        expect(machine.stepMeters, inInclusiveRange(0.1, 0.25));
        for (final scale in [machine.pace.keys, machine.pace.values]) {
          expect(scale, [...scale]..sort());
        }
        expect(machine.levels, machine.knowsPace ? isNotNull : isNull);
      }
      expect(machine.levels, 'poziomy 1–20');
    });
  });

  group('historia', () {
    final vo2max = endurance('6 × 2 min, 2 min Z1');
    final history = EnduranceHistory([
      enduranceWorkout(vo2max, _day(-14), output: 10, effort: 8),
      enduranceWorkout(
        endurance('3 × 2 min, 2 min Z1'),
        _day(-7),
        output: 9,
        variant: WorkoutVariant.deload,
      ),
      enduranceWorkout(
        endurance(
          '40 min Z2',
          name: 'Schody',
          equipment: EnduranceEquipment.stairs,
        ),
        _day(-13),
        output: 8,
      ),
      enduranceWorkout(
        endurance('8 × 2 min, 2 min Z1', name: ' vo2MAX '),
        _day(-1),
      ),
    ]);

    test('łączy wyniki po nazwie i sprzęcie', () {
      expect(history.series.map((series) => series.name), [
        ' vo2MAX ',
        'Schody',
      ]);
      final series = history.seriesOf(vo2max)!;
      expect(series.entries, hasLength(3));
      // Wpis bez prędkości nie trafia na wykres.
      expect(series.measured.map((entry) => entry.result.output), [10, 9]);
      expect(
        history.seriesOf(
          endurance('5 min', equipment: EnduranceEquipment.bike),
        ),
        isNull,
      );
    });

    test('„Poprzednio” pomija deload', () {
      final earlier = EnduranceHistory([
        enduranceWorkout(vo2max, _day(-14), output: 10),
        enduranceWorkout(
          vo2max,
          _day(-7),
          output: 9,
          variant: WorkoutVariant.deload,
        ),
      ]);
      expect(earlier.previousFor(vo2max)?.result.output, 10);
      // Gdy innego nie ma, lepszy taki niż żaden.
      final onlyDeload = EnduranceHistory([
        enduranceWorkout(
          vo2max,
          _day(-7),
          output: 9,
          variant: WorkoutVariant.deload,
        ),
      ]);
      expect(onlyDeload.previousFor(vo2max)?.result.output, 9);
      expect(earlier.previousFor(endurance('5 min', name: 'MLSS')), isNull);
    });

    test('do porównania tętna bierze ostatni taki sam protokół', () {
      final shorter = endurance('4 × 2 min, 2 min');
      CompletedWorkout measured(
        EnduranceExercise exercise,
        int day, {
        WorkoutVariant? variant,
        Duration late = Duration.zero,
      }) => enduranceWorkout(
        exercise,
        _day(day),
        variant: variant,
      ).withHeartRate(trackOf(_day(day).add(late), [(60, 150)]));
      final workouts = [
        measured(vo2max, -21),
        measured(shorter, -14),
        measured(shorter, -7, variant: WorkoutVariant.deload),
        enduranceWorkout(vo2max, _day(-3)),
        // Zegarek włączony dopiero po protokole.
        measured(vo2max, -2, late: const Duration(hours: 3)),
        measured(endurance('5 min', name: 'MLSS'), -1),
        measured(vo2max, 0),
        measured(vo2max, 1),
      ];
      EnduranceEntry todayIn(EnduranceHistory history) =>
          history.entries.firstWhere((entry) => entry.date == _day(0));
      DateTime? bestIn(List<CompletedWorkout> workouts) {
        final history = EnduranceHistory(workouts);
        return history.bestComparisonFor(todayIn(history))?.date;
      }

      // Te same odcinki trzy tygodnie temu mówią więcej niż inne tydzień temu.
      expect(bestIn(workouts), _day(-21));
      expect(bestIn(workouts.sublist(1)), _day(-14));
      // Bez zwykłego tygodnia lepszy deload niż nic.
      expect(bestIn(workouts.sublist(2)), _day(-7));
      expect(bestIn(workouts.sublist(3)), isNull);

      // Do wyboru są też późniejsze, ale nie ten sam i nie bez tętna.
      final history = EnduranceHistory(workouts);
      expect(
        [
          for (final entry in history.comparableTo(todayIn(history)))
            entry.date,
        ],
        [_day(1), _day(-7), _day(-14), _day(-21)],
      );
    });

    test('obciążenie tygodnia sumuje RPE × minuty i TRIMP', () {
      final easy = endurance('30 min Z2', warmUp: '', coolDown: '');
      final hard = endurance(
        '20 min Z4',
        name: 'MLSS',
        warmUp: '',
        coolDown: '',
      );
      final week = EnduranceHistory([
        enduranceWorkout(
          easy,
          _day(0),
          effort: 3,
        ).withHeartRate(trackOf(_day(0), [(1800, 130)])),
        enduranceWorkout(
          hard,
          _day(1),
          effort: 8,
        ).withHeartRate(trackOf(_day(1), [(1200, 170)])),
        enduranceWorkout(hard, _day(2)),
      ]).weeksUntil(_day(3)).single;
      expect(week.effortLoad, 3 * 30 + 8 * 20);
      // Przy tętnie maksymalnym 200 to 30 min w Z2 i 20 min w Z4.
      expect(week.trimpIn(HeartRateZones.fromMax(200)), 30 * 2 + 20 * 4);
      final bare = EnduranceHistory([enduranceWorkout(hard, _day(2))])
          .weeksUntil(_day(3))
          .single;
      expect(bare.effortLoad, isNull);
      expect(bare.trimpIn(HeartRateZones.fromMax(200)), isNull);
    });

    test('tygodnie idą po kolei, także te puste', () {
      final weeks = history.weeksUntil(_day(2));
      expect(weeks.map((week) => week.week), [
        TrainingWeek.of(_day(-14)),
        TrainingWeek.of(_day(-7)),
        TrainingWeek.of(_day(0)),
      ]);
      // Dwa protokoły w pierwszym tygodniu.
      expect(weeks.first.entries, hasLength(2));
      expect(weeks.first.hardTime, const Duration(minutes: 16));
      expect(weeks.last.entries, isEmpty);
      expect(weeks.last.easyTime, Duration.zero);
      expect(history.weeksUntil(_day(2), count: 2), hasLength(2));
      expect(EnduranceHistory(const []).weeksUntil(_day(2)), isEmpty);
    });

    test('sumuje dystans i przewyższenie na każdym sprzęcie', () {
      final week = history.weeksUntil(_day(2)).first;
      final [treadmill, stairs] = week.byEquipment(
        fallback: StairMachine.technogymClimb,
      );
      expect(treadmill.equipment, EnduranceEquipment.treadmill);
      expect(treadmill.meters, closeTo(2000, 0.01));
      expect(treadmill.climb, isNull);
      expect(stairs.meters, isNull);
      expect(stairs.climb!.isEstimated, isTrue);
      expect(stairs.time, const Duration(minutes: 56));
    });
  });
}
