import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/comeback.dart';
import 'package:planer_treningow/domain/endurance_equipment.dart';
import 'package:planer_treningow/domain/endurance_protocol.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/intensity.dart';
import 'package:planer_treningow/domain/lighter_week.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/taper.dart';
import 'package:planer_treningow/domain/week_change.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_session.dart';

import '../endurance.dart';

Matcher _throwsMessage(Pattern message) => throwsA(
  isA<AppException>().having(
    (error) => error.message,
    'komunikat',
    contains(message),
  ),
);

/// Odcinki jako „rola długość intensywność”.
List<String> _steps(EnduranceProtocol protocol) => [
  for (final step in protocol.steps)
    [
      step.role.name,
      if (step.interval > 0) '${step.interval}',
      '${step.length}',
      ?step.intensity?.toString(),
    ].join(' '),
];

String _half(String main) => protocol(main).halved.summary;

final _day = DateTime(2026, 12, 23, 18);

WorkoutSession _session(List<Exercise> exercises) => WorkoutSession(
  workout: Workout(name: 'A', mainExercises: exercises),
  startedAt: _day,
);

DateTime _at(int seconds) => _day.add(Duration(seconds: seconds));

void main() {
  group('protokół', () {
    test('rozkłada interwały na odcinki z rozgrzewką i rozchodzeniem', () {
      expect(
        _steps(
          protocol('2 × 3 min Z4, 1 min Z1', warmUp: '5 min Z2 → 1 min Z4'),
        ),
        [
          'warmUp 5 min Z2',
          'warmUp 1 min Z4',
          'work 1 3 min Z4',
          'recovery 1 min Z1',
          'work 2 3 min Z4',
          'coolDown 8 min Z1',
        ],
      );
    });

    test('między seriami jest dłuższa przerwa', () {
      final steps = _steps(
        protocol('2 × (2 × 30 s, 10 s), 3 min Z1', warmUp: '', coolDown: ''),
      );
      expect(steps, [
        'work 1 30 s target pace',
        'recovery 10 s',
        'work 2 30 s target pace',
        'recovery 3 min Z1',
        'work 3 30 s target pace',
        'recovery 10 s',
        'work 4 30 s target pace',
      ]);
      // Bez niej obowiązuje zwykła.
      expect(
        _steps(protocol('2 × (2 × 30 s, 10 s)', warmUp: '', coolDown: ''))[3],
        'recovery 10 s',
      );
    });

    test('piramida ma przerwy między odcinkami, a ciągły wysiłek nie', () {
      expect(_steps(protocol('1-2-1 min, 30 s', warmUp: '', coolDown: '')), [
        'work 1 1 min target pace',
        'recovery 30 s',
        'work 2 2 min target pace',
        'recovery 30 s',
        'work 3 1 min target pace',
      ]);
      expect(_steps(protocol('40 min 70%', warmUp: '', coolDown: '')), [
        'work 1 40 min 70% HRmax',
      ]);
    });

    test('łączny czas i dystans', () {
      expect(protocol('6 × 2 min, 2 min Z1').total, '38 min');
      expect(
        protocol('6 × 800 m, 2 min', warmUp: '', coolDown: '').total,
        '10 min + 4,8 km',
      );
      expect(protocol('10 min → 4 × 1 min, 1 min').intervals, 5);
    });

    test('krótki zapis pomija przerwy i intensywność', () {
      String short(String main) => protocol(main).shortSummary;
      expect(short('6 × 2 min Z4, 2 min Z1'), '6 × 2 min');
      expect(
        short('3 × (8 × 30 s, 30 s), między seriami 4 min'),
        '3 × 8 × 30 s',
      );
      expect(short('4-6-8-6-4 min, 2 min'), '4-6-8-6-4 min');
      expect(short('10 min → 5 min → 1 min'), '10 min → 5 min → …');
    });

    test('intensywność dzieli czas na mocny i lekki', () {
      final steps = protocol(
        '10 min Z2 → 5 min 70% → 5 min 80% → 5 min → 5 min 200 W',
        warmUp: '1 min Z4 → 1 min',
        coolDown: '1 min 6 km/h',
      ).steps;
      expect(steps.map((step) => step.isHard), [
        true, // Z4 w rozgrzewce
        false, // rozgrzewka bez podanej intensywności
        false,
        false,
        true,
        true,
        true, // moc w części głównej
        false, // prędkość w rozchodzeniu
      ]);
    });

    test('bez części głównej jest błędny', () {
      expect(
        () => EnduranceProtocol(main: const []),
        _throwsMessage('część główną'),
      );
    });
  });

  group('połowa pracy na lżejszy tydzień i taper', () {
    test('mniej odcinków, a ciągły wysiłek krótszy', () {
      expect(_half('6 × 2 min, 2 min Z1'), '3 × 2 min, przerwa 2 min Z1');
      expect(_half('5 × 3 min, 2 min'), '3 × 3 min, przerwa 2 min');
      expect(_half('2 × 10 min, 2 min'), '10 min');
      expect(_half('40 min 70%'), '20 min 70% HRmax');
      expect(_half('25 min Z2'), '12 min 30 s Z2');
      expect(_half('10 km Z2'), '5 km Z2');
      expect(_half('20 s'), '10 s');
      expect(_half('6 × 800 m, 90 s'), '3 × 800 m, przerwa 1 min 30 s');
      expect(
        _half('4-6-8-6-4 min, 2 min Z1'),
        '2-3-4-3-2 min, przerwa 2 min Z1',
      );
    });

    test('serie interwałów zachowują układ', () {
      expect(
        _half('3 × (8 × 30 s, 30 s), 3 min'),
        '3 × (4 × 30 s, przerwa 30 s), między seriami 3 min',
      );
      // Z dwóch odcinków zostaje jeden, więc serie są zwykłymi powtórzeniami.
      expect(
        _half('3 × (2 × 5 min, 1 min), 4 min Z1'),
        '3 × 5 min, przerwa 4 min Z1',
      );
      expect(_half('3 × (2 × 5 min, 1 min)'), '3 × 5 min, przerwa 1 min');
    });

    test('rozgrzewka i rozchodzenie zostają', () {
      final exercise = endurance('6 × 2 min, 2 min Z1');
      for (final lighter in [
        LighterWeek.lighten(exercise),
        Taper.taper(exercise),
        Taper.light(exercise),
      ]) {
        final protocol = (lighter as EnduranceExercise).protocol;
        expect(protocol.summary, '3 × 2 min, przerwa 2 min Z1');
        expect(protocol.warmUp, exercise.protocol.warmUp);
        expect(protocol.coolDown, exercise.protocol.coolDown);
      }
      // Pierwszy tydzień po przerwie zmniejsza liczbę serii, a nie protokół.
      expect(Comeback.trimExercise(exercise), same(exercise));
    });

    test('taper całego treningu zostawia wytrzymałość', () {
      final workout = Taper.apply(
        Workout(
          name: 'A',
          mainExercises: [
            StrengthExercise(name: 'Squat', reps: IntRange(3, 5), sets: 4),
            endurance('40 min 70%'),
          ],
        ),
        TaperPhase.taper,
      );
      expect(
        [
          for (final exercise in workout.exercisesIn(WorkoutPhase.main))
            exercise.prescription,
        ],
        ['2 × 3–5 powt.', '20 min 70% HRmax'],
      );
    });
  });

  group('ćwiczenie', () {
    test('zmienia część główną od wybranego tygodnia', () {
      final exercise = endurance(
        '6 × 2 min, 2 min Z1',
        weeks: {2: '8 × 2 min, 2 min Z1', 4: '4 × 4 min, 3 min Z1'},
      );
      expect(
        [for (var week = 1; week <= 5; week++) exercise.inWeek(week).goal],
        [
          '6 × 2 min, przerwa 2 min Z1',
          '8 × 2 min, przerwa 2 min Z1',
          '8 × 2 min, przerwa 2 min Z1',
          '4 × 4 min, przerwa 3 min Z1',
          '4 × 4 min, przerwa 3 min Z1',
        ],
      );
      expect(exercise.inWeek(4).changes, isEmpty);
      expect(
        (exercise.inWeek(4) as EnduranceExercise).protocol.warmUp,
        exercise.protocol.warmUp,
      );
    });

    test('zmiana serii nie pasuje do protokołu, a protokół do siły', () {
      expect(
        () => EnduranceExercise(
          name: 'VO2max',
          equipment: EnduranceEquipment.bike,
          protocol: protocol('10 min'),
          changes: [WeekChange(fromWeek: 2, sets: 3)],
        ),
        _throwsMessage('nie pasuje do rodzaju ćwiczenia'),
      );
      expect(
        () => StrengthExercise(
          name: 'Squat',
          reps: IntRange.exactly(5),
          changes: [
            WeekChange(fromWeek: 2, intervals: parseProtocolParts('10 min')),
          ],
        ),
        _throwsMessage('nie pasuje do rodzaju ćwiczenia'),
      );
    });

    test('opisuje sprzęt i cel bez liczby serii', () {
      final run = endurance('6 × 2 min, 2 min Z1', incline: 18);
      expect(run.equipmentLabel, 'Bieżnia · 18%');
      expect(run.prescription, '6 × 2 min, przerwa 2 min Z1');
      expect(run.sets, 1);
      expect(
        endurance(
          '10 min',
          equipment: EnduranceEquipment.other,
          equipmentName: 'Orbitrek',
        ).equipmentLabel,
        'Orbitrek',
      );
      expect(
        () => endurance('10 min', incline: 60),
        _throwsMessage('nachylenie'),
      );
    });
  });

  group('wynik', () {
    test('ma opis z wartością ze sprzętu', () {
      final exercise = endurance('6 × 2 min, 2 min Z1');
      expect(
        resultOf(exercise, output: 10.5, incline: 18, effort: 8).summary,
        '38 min · 10,5 km/h · 18% · RPE 8',
      );
      expect(resultOf(exercise).summary, '38 min');
      final stairs = endurance('40 min', equipment: EnduranceEquipment.stairs);
      expect(
        resultOf(stairs, output: 8, stepsPerMinute: 80).summary,
        '56 min · poziom 8 · 80 kroków/min',
      );
    });

    test('pilnuje granic', () {
      final exercise = endurance('10 min');
      expect(() => resultOf(exercise, output: 99), _throwsMessage('Prędkość'));
      expect(() => resultOf(exercise, effort: 11), _throwsMessage('RPE'));
      expect(
        () => resultOf(exercise, stepsPerMinute: 5),
        _throwsMessage('Kroki na minutę'),
      );
      expect(
        () => resultOf(exercise, incline: -1),
        _throwsMessage('Nachylenie'),
      );
      expect(
        () => resultOf(exercise, laps: const []),
        _throwsMessage('żadnego odcinka'),
      );
      // Długi bieg mieści się w granicy, choć zwykła seria by nie mogła.
      expect(resultOf(endurance('4 h', warmUp: '', coolDown: '')).value, 14400);
    });
  });

  group('trening', () {
    test('protokół zapisuje się raz, a cofnięty wraca do poprawienia', () {
      final exercise = endurance('2 × 1 min, 1 min', warmUp: '', coolDown: '');
      final session = _session([exercise]);
      expect(session.hasProgress, isFalse);
      final run = session.startRun(0, _at(0));
      expect(session.startRun(0, _at(5)), same(run));
      expect(session.hasProgress, isTrue);
      expect(session.hasResults, isFalse);
      run.advance(_at(200));
      session.logSet(0, resultOf(exercise, laps: run.laps, output: 12));
      expect(session.isStepComplete(0), isTrue);

      final removed = session.undoLastSet(0);
      expect(removed.summary, '3 min · 12 km/h');
      expect(session.runFor(0)?.isFinished, isTrue);
      expect(session.runFor(0)?.laps, run.laps);
      session.discardRun(0);
      expect(session.runFor(0), isNull);
      expect(session.hasProgress, isFalse);
    });

    test('zapisany protokół nie trafia do wpisu drugi raz', () {
      final exercise = endurance('2 × 1 min, 1 min', warmUp: '', coolDown: '');
      final session = _session([exercise]);
      final run = session.startRun(0, _at(0))..advance(_at(200));
      session.logSet(0, resultOf(exercise, laps: run.laps, output: 12));
      final results = session.finish(_at(300)).logs.single.results;
      expect(results.single.summary, '3 min · 12 km/h');
    });

    test('protokół nie liczy się do serii', () {
      final session = _session([
        StrengthExercise(name: 'Squat', reps: IntRange.exactly(5), sets: 3),
        endurance('10 min'),
      ]);
      expect(session.setProgress, (done: 0, planned: 3));
      session
        ..logSet(0, SetResult(measure: Measure.reps, value: 5))
        ..startRun(1, _at(0));
      expect(session.setProgress, (done: 1, planned: 3));
      final workout = session.finish(_at(60));
      expect(workout.logs, hasLength(2));
      expect(workout.totalSets, 1);
    });

    test('niezapisany protokół trafia do wpisu z tym, co zrobiono', () {
      final session = _session([endurance('10 min', warmUp: '', coolDown: '')]);
      session.startRun(0, _at(0));
      final workout = session.finish(_at(95));
      expect(workout.logs.single.results.single.summary, '1 min 35 s');
    });

    test('protokół zaczęty i od razu porzucony nie jest wynikiem', () {
      final session = _session([endurance('10 min')]);
      session.startRun(0, _at(0));
      expect(
        () => session.finish(_at(0)),
        _throwsMessage('Zapisz przynajmniej jedną serię'),
      );
    });

    test('zwykły wynik nie pasuje do protokołu i odwrotnie', () {
      final exercise = endurance('10 min', warmUp: '', coolDown: '');
      final squat = StrengthExercise(name: 'Squat', reps: IntRange.exactly(5));
      final session = _session([exercise, squat]);
      expect(
        () =>
            session.logSet(0, SetResult(measure: Measure.seconds, value: 600)),
        _throwsMessage('wyniku treningu wytrzymałościowego'),
      );
      expect(
        () => session.logSet(1, resultOf(exercise)),
        _throwsMessage('oczekiwano pola'),
      );
      expect(
        () => session.logSet(
          0,
          resultOf(
            exercise,
            laps: [
              (
                step: 7,
                start: Duration.zero,
                duration: const Duration(seconds: 5),
              ),
            ],
          ),
        ),
        _throwsMessage('spoza protokołu'),
      );
      expect(
        () => session.startRun(1, _at(0)),
        _throwsMessage('nie jest trening wytrzymałościowy'),
      );
    });
  });

  group('strefy tętna', () {
    test('liczą się od tętna maksymalnego', () {
      final zones = HeartRateZones.fromMax(190);
      expect(
        [for (var zone = 1; zone <= 5; zone++) zones.rangeOf(zone)],
        ['95–114', '114–133', '133–152', '152–171', '171–190'],
      );
      expect(zones.isCustom, isFalse);
      expect(zones.describe(ZoneIntensity(2)), '114–133');
      expect(zones.describe(HeartRateIntensity(70)), '133');
      expect(zones.describe(const TargetIntensity()), isNull);
      expect(zones.describe(null), isNull);
    });

    test('mogą być przepisane z zegarka', () {
      final zones = HeartRateZones(188, [100, 120, 140, 160, 175]);
      expect(zones.isCustom, isTrue);
      expect(zones.rangeOf(5), '175–188');
      expect(
        () => HeartRateZones(188, [100, 120, 119, 160, 175]),
        _throwsMessage('muszą rosnąć'),
      );
      expect(
        () => HeartRateZones(170, [100, 120, 140, 160, 175]),
        _throwsMessage('muszą rosnąć'),
      );
      expect(() => HeartRateZones.fromMax(90), _throwsMessage('od 100 do 230'));
      expect(
        () => HeartRateZones(188, [100, 120]),
        _throwsMessage('od Z1 do Z5'),
      );
    });
  });
}
